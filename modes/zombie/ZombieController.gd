extends Node3D
# ZombieController.gd — Kontroler modular untuk ZOMBIE INFECTION (15 Survivor vs 1 Alpha Zombie).

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const ZombieAiHelper = preload("res://modes/zombie/ZombieAiHelper.gd")

const BITE_RANGE: float = 2.65
const BITE_DAMAGE: float = 42.0
const BITE_COOLDOWN: float = 0.65

var main_node: Node = null
var match_timer: float = 120.0
var _ended: bool = false
var _bite_cd: Dictionary = {}          # zombie_id -> float
var _zombie_respawns: Array = []       # list of float countdowns

var _hud_layer: CanvasLayer = null
var _surv_lbl: Label = null
var _zomb_lbl: Label = null
var _timer_lbl: Label = null

func setup(main_ref: Node, options: Dictionary) -> void:
	main_node = main_ref
	match_timer = float(clampi(int(options.get("duration_sec", 120)), 60, 240))
	_ended = false
	_bite_cd.clear()
	_zombie_respawns.clear()

	# Konversi semua 16 unit: 15 jadi Survivor (team 0, bersenjata pistol), 1 jadi Alpha Zombie (team 1)
	var units: Array = get_tree().get_nodes_in_group("units")
	var alpha_picked: bool = false
	for u in units:
		if not is_instance_valid(u) or u.is_dead:
			continue
		if not alpha_picked and int(u.team) == 1 and not u.is_player_controlled:
			alpha_picked = true
			_make_zombie(u, true)
		else:
			u.team = 0
			if u.has_method("equip_weapon"):
				u.equip_weapon("pistol")

	_build_hud()
	_update_hud()
	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("🧟 WABAH ZOMBIE DIMULAI! 15 SURVIVOR vs 1 ALPHA ZOMBIE!")

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return ZombieAiHelper.decide_target(self, unit)

func _make_zombie(u: Node3D, is_alpha: bool) -> void:
	u.team = 1
	u.is_player_controlled = false
	if u.has_method("equip_weapon"):
		u.equip_weapon("none")
	u.max_hp = 260.0 if is_alpha else 150.0
	u.hp = u.max_hp
	if is_alpha:
		u.scale = Vector3(1.24, 1.24, 1.24)
	# Pasang aura hijau beracun di bawah kaki Zombie
	var aura := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.32
	aura.mesh = torus
	aura.rotation_degrees.x = 90.0
	aura.position = Vector3(0.0, 0.2, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 1.0, 0.28)
	mat.emission_enabled = true
	mat.emission = Color(0.22, 1.0, 0.28)
	mat.emission_energy_multiplier = 2.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura.material_override = mat
	u.add_child(aura)

func on_unit_died(victim: Node3D) -> void:
	if _ended or main_node == null or victim == null or not is_instance_valid(victim):
		return
	var vteam: int = int(victim.team)
	var vpos: Vector3 = victim.global_position
	if vteam == 0:
		# Survivor gugur -> langsung bangkit jadi Zombie di tempat!
		var nz: Node3D = main_node.spawn_unit(1, vpos, false, "soldier")
		_make_zombie(nz, false)
		if main_node.has_method("show_banner"):
			main_node.show_banner("🧟 1 SURVIVOR TERINFEKSI! KAWANAN ZOMBIE BERTAMBAH!")
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("explosion", 0.55)
	elif vteam == 1:
		# Zombie ditembak mati -> antre respawn di pinggir arena 2.5 detik lagi
		_zombie_respawns.append(2.5)
		if main_node.has_method("add_player_xp"):
			main_node.add_player_xp(25, vpos + Vector3(0, 2.5, 0))

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	match_timer = maxf(0.0, match_timer - delta)

	# Respawn antrean Zombie di tepi arena
	for i in range(_zombie_respawns.size() - 1, -1, -1):
		_zombie_respawns[i] = float(_zombie_respawns[i]) - delta
		if float(_zombie_respawns[i]) <= 0.0:
			_zombie_respawns.remove_at(i)
			var ang: float = randf() * TAU
			var sx: float = cos(ang) * 32.0
			var sz: float = sin(ang) * 32.0
			var gy: float = main_node.get_ground_height(sx, sz) if main_node.has_method("get_ground_height") else 0.0
			var nz: Node3D = main_node.spawn_unit(1, Vector3(sx, gy, sz), false, "soldier")
			_make_zombie(nz, false)

	# Cek cakaran Zombie & hitung jumlah Survivor / Zombie
	var survivors: Array = []
	var zombies: Array = []
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		if int(u.team) == 0:
			if String(u.weapon) == "none" and u.has_method("equip_weapon"):
				u.equip_weapon("pistol")
			elif int(u.ammo) <= 1:
				u.ammo = 18
			survivors.append(u)
		elif int(u.team) == 1:
			zombies.append(u)

	for z in zombies:
		var zid: int = z.get_instance_id()
		var cd: float = maxf(0.0, float(_bite_cd.get(zid, 0.0)) - delta)
		if cd <= 0.0:
			for s in survivors:
				if not is_instance_valid(s) or s.is_dead:
					continue
				if z.global_position.distance_to(s.global_position) <= BITE_RANGE:
					var push: Vector3 = (s.global_position - z.global_position).normalized() * 6.0
					s.take_damage(BITE_DAMAGE, push, 1)
					cd = BITE_COOLDOWN
					break
		_bite_cd[zid] = cd

	_update_hud_counts(survivors.size(), zombies.size())

	if survivors.size() <= 0:
		_trigger_victory(false)
		return
	if match_timer <= 0.0:
		_trigger_victory(true)

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)

	var bar := PanelContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 0.0
	bar.offset_left = -220
	bar.offset_right = 220
	bar.offset_top = 12
	bar.offset_bottom = 64
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.06, 0.12, 0.08, 0.90), 16, Color(0.32, 0.98, 0.40), 3, 4, 8))
	_hud_layer.add_child(bar)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 16)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hb)

	_surv_lbl = UiTheme.label("🛡️ SURVIVOR: 15", 16, Color(0.45, 0.88, 1.0), 5)
	_surv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_surv_lbl)

	_timer_lbl = UiTheme.label("02:00", 18, UiTheme.COL_GOLD, 6)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_zomb_lbl = UiTheme.label("🧟 ZOMBIE: 1", 16, Color(0.36, 1.0, 0.42), 5)
	_zomb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_zomb_lbl)

func _update_hud() -> void:
	_update_hud_counts(15, 1)

func _update_hud_counts(surv: int, zomb: int) -> void:
	if _surv_lbl != null:
		_surv_lbl.text = "🛡️ SURVIVOR: %d" % surv
	if _zomb_lbl != null:
		_zomb_lbl.text = "🧟 ZOMBIE: %d" % zomb
	if _timer_lbl != null:
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]

func _trigger_victory(survivors_won: bool) -> void:
	if _ended:
		return
	_ended = true
	var title: String = "SURVIVOR SELAMAT! WABAH BERAKHIR!" if survivors_won else "WABAH ZOMBIE MENGUASAI ARENA!"
	if survivors_won and main_node != null:
		VictoryShowcase.launch(main_node, TeamColors.palette(int(main_node.team_color_idx[0]))["main"], Color(0.36, 1.0, 0.42), 4)
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, survivors_won)
