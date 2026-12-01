extends Node3D
# ZombieController.gd — Kontroler modular untuk ZOMBIE INFECTION (15 Survivor vs 1 Alpha Zombie).
# - Survivor AI punya peran jelas: menjaga markas & membangun pertahanan/menara/barikade + ambil senjata, menyerang, dan flanker.
# - Zombie tampil berbeda dari 4 tim utama (kostum Mummy perban & Pocong kain kafan dengan warna pucat/ungu gelap agar langsung terlihat).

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
var _build_cd: float = 6.0
var _build_count: int = 0
var _defense_nodes: Array = []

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
	_defense_nodes.clear()
	_build_cd = 3.5
	_build_count = 0

	# Sebarkan senjata awal pada Survivor (bazooka/heavy/pistol) dan pilih 1 Alpha Zombie
	var units: Array = get_tree().get_nodes_in_group("units")
	var alpha_picked: bool = false
	var surv_idx: int = 0
	for u in units:
		if not is_instance_valid(u) or u.is_dead:
			continue
		if not alpha_picked and int(u.team) == 1 and not u.is_player_controlled:
			alpha_picked = true
			_make_zombie(u, true, "mummy")
		else:
			u.team = 0
			var w_kind: String = "pistol"
			if surv_idx % 5 == 1:
				w_kind = "bazooka"
			elif surv_idx % 5 == 3:
				w_kind = "heavy"
			surv_idx += 1
			if u.has_method("equip_weapon"):
				u.equip_weapon(w_kind)

	_build_hud()
	_update_hud()
	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("🧟 WABAH ZOMBIE DIMULAI! 15 SURVIVOR vs 1 ALPHA MUMMY/POCONG!")

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null
	for dn in _defense_nodes:
		if is_instance_valid(dn):
			dn.queue_free()
	_defense_nodes.clear()

func get_ai_target(unit: Node3D) -> Dictionary:
	return ZombieAiHelper.decide_target(self, unit)

func _apply_zombie_costume(u: Node3D, style_kind: String, is_alpha: bool) -> void:
	# Warnai mesh unit agar berbeda dari 4 warna tim utama (0=Biru, 1=Merah, 2=Kuning, 3=Hijau)
	var shroud_col := Color(0.84, 0.80, 0.72) if style_kind == "mummy" else Color(0.92, 0.94, 0.98)
	var trim_col := Color(0.24, 0.12, 0.34) if style_kind == "mummy" else Color(0.18, 0.08, 0.28)
	var glow_col := Color(0.72, 0.28, 1.0) if style_kind == "mummy" else Color(0.95, 0.35, 0.65)

	for ch in u.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			var mat := StandardMaterial3D.new()
			mat.albedo_color = shroud_col
			mat.roughness = 0.85
			mat.emission_enabled = true
			mat.emission = trim_col
			mat.emission_energy_multiplier = 0.65
			mi.material_override = mat

	# Hapus indikator lama jika ada lalu pasang siluet Mummy (lilitan perban) atau Pocong (kain kafan & ikatan kepala)
	var old_costume: Node = u.get_node_or_null("ZombieCostume")
	if old_costume != null:
		old_costume.queue_free()

	var root_cos := Node3D.new()
	root_cos.name = "ZombieCostume"
	u.add_child(root_cos)

	if style_kind == "mummy":
		# Lilitan perban Mummy melingkari badan & kepala
		var band_mat := StandardMaterial3D.new()
		band_mat.albedo_color = Color(0.88, 0.84, 0.75)
		band_mat.roughness = 0.9
		var y_bands: Array = [0.75, 1.35, 1.95, 2.55]
		for yb in y_bands:
			var cyl := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.72
			cm.bottom_radius = 0.76
			cm.height = 0.24
			cyl.mesh = cm
			cyl.position = Vector3(0.0, float(yb), 0.0)
			cyl.material_override = band_mat
			root_cos.add_child(cyl)
	else:
		# Siluet Pocong: kain kafan putih menjuntai + ikatan puncak kepala
		var shroud_mat := StandardMaterial3D.new()
		shroud_mat.albedo_color = Color(0.94, 0.95, 0.99)
		shroud_mat.roughness = 0.75
		var cone := MeshInstance3D.new()
		var cmesh := CylinderMesh.new()
		cmesh.top_radius = 0.56
		cmesh.bottom_radius = 0.96
		cmesh.height = 2.45
		cone.mesh = cmesh
		cone.position = Vector3(0.0, 1.25, 0.0)
		cone.material_override = shroud_mat
		root_cos.add_child(cone)

		var tie_mat := StandardMaterial3D.new()
		tie_mat.albedo_color = Color(0.28, 0.14, 0.42)
		var knot := MeshInstance3D.new()
		var kmesh := SphereMesh.new()
		kmesh.radius = 0.24
		kmesh.height = 0.48
		knot.mesh = kmesh
		knot.position = Vector3(0.0, 2.85, 0.0)
		knot.material_override = tie_mat
		root_cos.add_child(knot)

	# Cincin penanda bawah kaki warna ungu-magenta agar kontras dari tim 0..3
	var aura := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.35
	aura.mesh = torus
	aura.rotation_degrees.x = 90.0
	aura.position = Vector3(0.0, 0.2, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = glow_col
	amat.emission_enabled = true
	amat.emission = glow_col
	amat.emission_energy_multiplier = 2.6 if is_alpha else 1.8
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura.material_override = amat
	root_cos.add_child(aura)

func _make_zombie(u: Node3D, is_alpha: bool, style_kind: String = "pocong") -> void:
	u.team = 1
	u.is_player_controlled = false
	if u.has_method("equip_weapon"):
		u.equip_weapon("none")
	u.max_hp = 260.0 if is_alpha else 150.0
	u.hp = u.max_hp
	if is_alpha:
		u.scale = Vector3(1.24, 1.24, 1.24)
	_apply_zombie_costume(u, style_kind, is_alpha)

func _spawn_survivor_defense() -> void:
	if main_node == null or _build_count >= 6:
		return
	var b2: Vector2 = main_node.base_xz(0) if main_node.has_method("base_xz") else Vector2(-18.0, 0.0)
	var d2: Vector2 = main_node.team_dir(0) if main_node.has_method("team_dir") else Vector2(1.0, 0.0)
	var perp := Vector2(-d2.y, d2.x)
	var dist_fwd: float = 13.0 + float(_build_count % 3) * 3.5
	var side_lat: float = (-1.0 if _build_count % 2 == 0 else 1.0) * (6.0 + float(_build_count / 2) * 3.0)
	var p2: Vector2 = b2 + d2 * dist_fwd + perp * side_lat
	var gy: float = main_node.get_ground_height(p2.x, p2.y) if main_node.has_method("get_ground_height") else 0.0

	var bar := StaticBody3D.new()
	bar.collision_layer = 3
	bar.position = Vector3(p2.x, gy, p2.y)
	bar.rotation.y = atan2(-d2.y, d2.x)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 2.2, 4.2)
	col.shape = box
	bar.add_child(col)

	var mesh_i := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.4, 2.2, 4.2)
	mesh_i.mesh = bmesh
	mesh_i.position = Vector3(0.0, 1.1, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.20, 0.62, 0.96, 0.82)
	m.emission_enabled = true
	m.emission = Color(0.14, 0.56, 0.95)
	m.emission_energy_multiplier = 0.9
	mesh_i.material_override = m
	bar.add_child(mesh_i)

	add_child(bar)
	_defense_nodes.append(bar)
	_build_count += 1
	if main_node.has_method("play_sfx"):
		main_node.play_sfx("build", -1.5)

func on_unit_died(victim: Node3D) -> void:
	if _ended or main_node == null or victim == null or not is_instance_valid(victim):
		return
	var vteam: int = int(victim.team)
	var vpos: Vector3 = victim.global_position
	if vteam == 0:
		# Survivor gugur -> langsung bangkit jadi Mummy atau Pocong di tempat!
		var style_k: String = "mummy" if (abs(victim.get_instance_id()) % 2 == 0) else "pocong"
		var nz: Node3D = main_node.spawn_unit(1, vpos, false, "soldier")
		_make_zombie(nz, false, style_k)
		if main_node.has_method("show_banner"):
			var label_z: String = "MUMMY" if style_k == "mummy" else "POCONG"
			main_node.show_banner("🧟 1 SURVIVOR JADI %s! WAWASPADA!" % label_z)
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("explosion", 0.55)
	elif vteam == 1:
		# Zombie tumbang -> antre respawn di pinggir arena 2.5 detik lagi
		_zombie_respawns.append(2.5)
		if main_node.has_method("add_player_xp"):
			main_node.add_player_xp(25, vpos + Vector3(0, 2.5, 0))

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	match_timer = maxf(0.0, match_timer - delta)

	# AI Survivor membangun barikade pertahanan secara bertahap di area markas/pos
	_build_cd -= delta
	if _build_cd <= 0.0:
		_build_cd = 7.5
		_spawn_survivor_defense()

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
			var style_k: String = "mummy" if (i % 2 == 0) else "pocong"
			_make_zombie(nz, false, style_k)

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
	if main_node != null and "stats" in main_node:
		main_node.stats.mode_result(1 if survivors_won else 0, {"survivors_won": survivors_won})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, survivors_won)
