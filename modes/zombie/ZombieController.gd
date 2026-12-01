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
var _zt: Dictionary = {}               # zombie_id -> survivor_id yang sedang diincar (dipakai AI agar target tersebar)
var _respawn_n: int = 0

# Tipe zombie: HP, kecepatan, damage cakar, jeda cakar, jangkauan, skala badan
const ZKINDS: Dictionary = {
	"mummy": {"hp": 150.0, "speed": 5.6, "dmg": 42.0, "cd": 0.65, "range": 2.65, "scale": 1.0, "name": "MUMMY"},
	"pocong": {"hp": 125.0, "speed": 5.0, "dmg": 55.0, "cd": 0.95, "range": 2.9, "scale": 1.0, "name": "POCONG"},
	"runner": {"hp": 90.0, "speed": 7.0, "dmg": 28.0, "cd": 0.45, "range": 2.4, "scale": 0.88, "name": "RUNNER"},
	"brute": {"hp": 340.0, "speed": 4.4, "dmg": 62.0, "cd": 1.05, "range": 3.2, "scale": 1.45, "name": "BRUTE"},
}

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
	_zt.clear()
	_respawn_n = 0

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
			# Peran tetap + sektor unik (tersebar 360 derajat di sekitar markas)
			var roles: Array = ["attacker", "builder", "defender", "supplier"]
			u.set_meta("zrole", String(roles[surv_idx % 4]))
			u.set_meta("zsector", float(surv_idx) / 15.0 * TAU)
			surv_idx += 1
			if u.has_method("equip_weapon"):
				u.equip_weapon(w_kind)

	_build_hud()
	_update_hud()
	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("🧟 WABAH ZOMBIE DIMULAI! 15 SURVIVOR vs 1 ALPHA MUMMY!")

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
	if style_kind == "runner":
		shroud_col = Color(0.50, 0.86, 0.48)
		trim_col = Color(0.10, 0.34, 0.08)
		glow_col = Color(0.62, 1.0, 0.20)
	elif style_kind == "brute":
		shroud_col = Color(0.58, 0.20, 0.17)
		trim_col = Color(0.36, 0.06, 0.04)
		glow_col = Color(1.0, 0.42, 0.10)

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
	elif style_kind == "runner":
		# Runner: kurus & hijau, dua sirip tulang di punggung
		var fin_mat := StandardMaterial3D.new()
		fin_mat.albedo_color = Color(0.85, 1.0, 0.45)
		fin_mat.emission_enabled = true
		fin_mat.emission = Color(0.4, 0.9, 0.1)
		for fx in [-0.28, 0.28]:
			var fin := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.12, 1.1, 0.5)
			fin.mesh = fm
			fin.position = Vector3(float(fx), 1.7, -0.5)
			fin.material_override = fin_mat
			root_cos.add_child(fin)
	elif style_kind == "brute":
		# Brute: besar, duri bahu menyala oranye
		var spike_mat := StandardMaterial3D.new()
		spike_mat.albedo_color = Color(0.25, 0.08, 0.06)
		spike_mat.emission_enabled = true
		spike_mat.emission = Color(1.0, 0.35, 0.05)
		spike_mat.emission_energy_multiplier = 1.2
		for sx in [-0.75, 0.75]:
			var sp := MeshInstance3D.new()
			var cm2 := CylinderMesh.new()
			cm2.top_radius = 0.0
			cm2.bottom_radius = 0.3
			cm2.height = 0.9
			sp.mesh = cm2
			sp.position = Vector3(float(sx), 2.35, 0.0)
			sp.rotation_degrees.z = -35.0 * signf(float(sx))
			sp.material_override = spike_mat
			root_cos.add_child(sp)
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
	var zk: Dictionary = ZKINDS.get(style_kind, ZKINDS["mummy"])
	u.set_meta("zkind", style_kind)
	u.max_hp = 260.0 if is_alpha else float(zk["hp"])
	u.hp = u.max_hp
	u.move_speed = float(zk["speed"]) * (1.1 if is_alpha else 1.0)
	var sc: float = float(zk["scale"]) * (1.24 if is_alpha else 1.0)
	u.scale = Vector3(sc, sc, sc)
	_apply_zombie_costume(u, style_kind, is_alpha)

# Titik barikade berikutnya: melingkar mengelilingi markas (6 titik), dipakai builder sebagai tujuan
func get_build_site() -> Variant:
	if main_node == null or _build_count >= 6:
		return null
	var b2: Vector2 = main_node.base_xz(0) if main_node.has_method("base_xz") else Vector2(-18.0, 0.0)
	var ang: float = float(_build_count) * TAU / 6.0 + 0.5
	var p2: Vector2 = b2 + Vector2(cos(ang), sin(ang)) * 14.0
	p2.x = clampf(p2.x, -34.0, 34.0)
	p2.y = clampf(p2.y, -34.0, 34.0)
	var gy: float = main_node.get_ground_height(p2.x, p2.y) if main_node.has_method("get_ground_height") else 0.0
	return Vector3(p2.x, gy, p2.y)

func _builder_near_site() -> bool:
	var site: Variant = get_build_site()
	if not (site is Vector3):
		return false
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and int(u.team) == 0 and String(u.get_meta("zrole", "")) == "builder":
			var up: Vector3 = u.global_position
			if Vector2(up.x - site.x, up.z - site.z).length() < 7.0:
				return true
	return false

func _spawn_survivor_defense() -> void:
	var site: Variant = get_build_site()
	if main_node == null or not (site is Vector3):
		return
	var b2: Vector2 = main_node.base_xz(0) if main_node.has_method("base_xz") else Vector2(-18.0, 0.0)
	var p2 := Vector2(site.x, site.z)
	var d2: Vector2 = (p2 - b2).normalized()   # barikade berdiri melintang menghadap keluar dari markas
	var gy: float = float(site.y)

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
		var vw: String = String(victim.weapon)
		var style_k: String = "mummy"
		if vw == "heavy":
			style_k = "brute"
		elif vw == "bazooka":
			style_k = "pocong"
		elif abs(victim.get_instance_id()) % 2 == 0:
			style_k = "runner"
		var nz: Node3D = main_node.spawn_unit(1, vpos, false, "soldier")
		_make_zombie(nz, false, style_k)
		if main_node.has_method("show_banner"):
			main_node.show_banner("🧟 1 SURVIVOR JADI %s! WASPADA!" % String(ZKINDS[style_k]["name"]))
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
	_build_cd -= delta * (1.0 if _builder_near_site() else 0.3)
	if _build_cd <= 0.0:
		_build_cd = 6.0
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
			var cycle: Array = ["mummy", "runner", "pocong", "mummy", "brute"]
			var style_k: String = String(cycle[_respawn_n % cycle.size()])
			_respawn_n += 1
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
		var zk: Dictionary = ZKINDS.get(String(z.get_meta("zkind", "mummy")), ZKINDS["mummy"])
		var cd: float = maxf(0.0, float(_bite_cd.get(zid, 0.0)) - delta)
		if cd <= 0.0:
			for s in survivors:
				if not is_instance_valid(s) or s.is_dead:
					continue
				if z.global_position.distance_to(s.global_position) <= float(zk["range"]):
					var push: Vector3 = (s.global_position - z.global_position).normalized() * (9.0 if String(z.get_meta("zkind", "")) == "brute" else 6.0)
					s.take_damage(float(zk["dmg"]), push, 1)
					cd = float(zk["cd"])
					break
		_bite_cd[zid] = cd
	# Bersihkan catatan target zombie yang sudah mati
	for k in _zt.keys():
		if not is_instance_id_valid(int(k)):
			_zt.erase(k)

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
