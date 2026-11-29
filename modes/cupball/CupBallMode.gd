extends Node3D
# Mode CUP BALL 5v5 FUTSAL (Sepak Bola Futsal Arcade + AI Cerdas + Turnamen 3 Babak).
# Formasi 5v5: 1 Kiper, 1 Anchor (Bek), 2 Flank (Sayap Kiri/Kanan), 1 Pivot/Striker (User di Tim A).

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")

signal exit_requested
signal restart_requested

const HALF_X: float = 32.0
const HALF_Z: float = 19.5
const GOAL_HALF_Z: float = 5.6
const BALL_RADIUS: float = 1.40
const MATCH_SECONDS: float = 120.0
const SAVE_PATH: String = "user://cup_progress.json"

const ROUND_NAMES: Array = ["", "PEREMPAT FINAL", "SEMIFINAL", "FINAL PIALA EMAS"]
const PITCH_THEMES: Dictionary = {
	"island": Color(0.16, 0.56, 0.24),
	"canyon": Color(0.68, 0.42, 0.22),
	"factory": Color(0.14, 0.20, 0.30),
	"arctic": Color(0.72, 0.86, 0.96),
}

var map_id: String = "island"
var difficulty: String = "normal"
var player_color_idx: int = 0
var enemy_color_idx: int = 1
var is_tournament: bool = true
var cup_round: int = 1
var _sfx_owner: Node = null

var _cam: Camera3D
var _ball_node: Node3D
var _ball_pos: Vector3 = Vector3(0, BALL_RADIUS, 0)
var _ball_vel: Vector3 = Vector3.ZERO
var _players: Array = []     # {node, home, pos, yaw, team, role, is_player, dash_cd, kick_cd}

var _crowd_mmi: MultiMeshInstance3D = null
var _crowd_base: Array = []  # Array of {pos: Vector3, phase: float, yaw: float}
var _crowd_t: float = 0.0
var _score_a: int = 0
var _score_b: int = 0
var _time_left: float = MATCH_SECONDS
var _goal_pause: float = 0.0
var _match_over: bool = false

# Kontrol sentuh
var _joy_vec: Vector2 = Vector2.ZERO
var _joy_touch_id: int = -1

# HUD
var _canvas: CanvasLayer
var _score_lbl: Label
var _timer_lbl: Label
var _round_lbl: Label
var _banner_lbl: Label
var _banner_t: float = 0.0
var _joy_bg: Control
var _joy_knob: Control
var _end_overlay: Control
var _end_title: Label
var _end_sub: Label
var _next_btn: Button

func start_mode(cfg: Dictionary) -> void:
	map_id = String(cfg.get("map", "island"))
	difficulty = String(cfg.get("difficulty", "normal"))
	player_color_idx = int(cfg.get("player_color", 0))
	enemy_color_idx = int(cfg.get("enemy_color", TeamColors.enemy_for(player_color_idx)))
	var opts: Dictionary = cfg.get("options", {})
	is_tournament = (String(opts.get("format", "cup")) == "cup")
	cup_round = clampi(int(opts.get("round", 1)), 1, 3)
	_sfx_owner = cfg.get("sfx_owner", null)

	_build_stadium()
	_build_ball()
	_spawn_teams()
	_setup_camera()
	_build_hud()
	_reset_kickoff()
	_show_banner(("%s — FUTSAL 5v5 KICK OFF!" % String(ROUND_NAMES[cup_round])) if is_tournament else "FUTSAL 5v5 — KICK OFF!")

func _play_sfx(sfx_name: String, vol: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.play_sfx(sfx_name, vol)

func _show_banner(txt: String) -> void:
	if _banner_lbl != null:
		_banner_lbl.text = txt
		_banner_lbl.visible = true
		_banner_t = 2.4

func _build_stadium() -> void:
	var turf_col: Color = PITCH_THEMES.get(map_id, PITCH_THEMES["island"])
	# Lantai dasar stadion luar
	var outer := MeshInstance3D.new()
	var om := BoxMesh.new()
	om.size = Vector3(HALF_X * 2.0 + 54.0, 0.6, HALF_Z * 2.0 + 48.0)
	outer.mesh = om
	outer.position = Vector3(0, -0.45, 0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.10, 0.13, 0.20)
	omat.roughness = 0.90
	outer.material_override = omat
	add_child(outer)

	# Lapangan rumput bergaris-garis (striped mowed turf ala stadion profesional)
	var stripe_cnt: int = 12
	var stripe_w: float = (HALF_X * 2.0 + 2.0) / float(stripe_cnt)
	var mat_a := StandardMaterial3D.new()
	mat_a.albedo_color = turf_col
	mat_a.roughness = 0.84
	var mat_b := StandardMaterial3D.new()
	mat_b.albedo_color = turf_col.lightened(0.08)
	mat_b.roughness = 0.84
	for i in range(stripe_cnt):
		var st_mi := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(stripe_w + 0.04, 0.36, HALF_Z * 2.0 + 2.0)
		st_mi.mesh = sm
		st_mi.position = Vector3(-(HALF_X + 1.0) + (float(i) + 0.5) * stripe_w, -0.18, 0.0)
		st_mi.material_override = mat_a if (i % 2 == 0) else mat_b
		add_child(st_mi)

	# Garis lapangan putih (tepi, tengah, lingkaran tengah, kotak penalti)
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.96, 0.98, 1.0)
	_add_line_box(Vector3(0, 0.03, 0), Vector3(0.35, 0.05, HALF_Z * 2.0), line_mat)
	_add_line_box(Vector3(0, 0.03, -HALF_Z), Vector3(HALF_X * 2.0, 0.05, 0.30), line_mat)
	_add_line_box(Vector3(0, 0.03, HALF_Z), Vector3(HALF_X * 2.0, 0.05, 0.30), line_mat)
	_add_line_box(Vector3(-HALF_X, 0.03, 0), Vector3(0.30, 0.05, HALF_Z * 2.0), line_mat)
	_add_line_box(Vector3(HALF_X, 0.03, 0), Vector3(0.30, 0.05, HALF_Z * 2.0), line_mat)

	var mid_c := MeshInstance3D.new()
	var mct := TorusMesh.new()
	mct.inner_radius = 4.8
	mct.outer_radius = 5.15
	mct.rings = 40
	mid_c.mesh = mct
	mid_c.position = Vector3(0, 0.05, 0)
	mid_c.material_override = line_mat
	add_child(mid_c)

	for sx in [-1.0, 1.0]:
		var px: float = sx * (HALF_X - 8.5)
		_add_line_box(Vector3(px, 0.03, 0), Vector3(0.28, 0.05, 16.0), line_mat)
		_add_line_box(Vector3(sx * (HALF_X - 4.25), 0.03, -8.0), Vector3(8.5, 0.05, 0.28), line_mat)
		_add_line_box(Vector3(sx * (HALF_X - 4.25), 0.03, 8.0), Vector3(8.5, 0.05, 0.28), line_mat)

	# Papan LED iklan perimeter bercahaya di pinggir lapangan
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.08, 0.16, 0.34)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.14, 0.72, 1.0)
	led_mat.emission_energy_multiplier = 0.75
	for sz in [-HALF_Z - 1.2, HALF_Z + 1.2]:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(HALF_X * 2.0 + 2.4, 1.5, 0.7)
		w.mesh = wm
		w.position = Vector3(0, 0.75, sz)
		w.material_override = led_mat
		add_child(w)
	var banner_txt := Label3D.new()
	banner_txt.text = "★  THE CUP TIP  ·  FUTSAL STADIUM 5v5  ·  NUFAT.ID  ★"
	banner_txt.position = Vector3(0, 0.95, -HALF_Z - 0.75)
	banner_txt.font_size = 46
	banner_txt.outline_size = 8
	banner_txt.modulate = Color(1.0, 0.88, 0.20)
	add_child(banner_txt)

	# Gawang Kiri & Kanan lengkap dengan jaring 3D
	var pal_a: Dictionary = TeamColors.palette(player_color_idx)
	var pal_b: Dictionary = TeamColors.palette(enemy_color_idx)
	_build_goal(-HALF_X, pal_a["glow"], -1.0)
	_build_goal(HALF_X, pal_b["glow"], 1.0)

	# Tribun Penonton 4 Tingkat + 320 Penonton Bersorak + 4 Menara Lampu Sorot Stadion!
	_build_grandstands_and_crowd(pal_a["main"], pal_b["main"])
	_build_floodlights()

func _build_grandstands_and_crowd(col_a: Color, col_b: Color) -> void:
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.18, 0.22, 0.32)
	concrete.roughness = 0.72
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.12, 0.16, 0.26)
	roof_mat.metallic = 0.35
	roof_mat.roughness = 0.45

	_crowd_base.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var crowd_colors: Array = [
		col_a, col_b, Color(1.0, 0.82, 0.16), Color(0.96, 0.96, 1.0),
		Color(0.20, 0.88, 1.0), Color(0.98, 0.44, 0.16), Color(0.18, 0.86, 0.46),
	]
	var crowd_col_list: Array = []

	# Tribun Utara (-Z, paling terlihat dari kamera!) & Tribun Selatan (+Z, lebih rendah agar tak halangi kamera)
	for tier in range(4):
		var y: float = 1.2 + float(tier) * 1.45
		var z_n: float = -(HALF_Z + 3.8 + float(tier) * 2.1)
		var stand := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(HALF_X * 2.0 + 6.0, 1.35, 2.0)
		stand.mesh = sm
		stand.position = Vector3(0, y, z_n)
		stand.material_override = concrete
		add_child(stand)
		# Penonton duduk berjajar di tribun utara
		var seats: int = 34
		for s_i in range(seats):
			if rng.randf() < 0.14:
				continue
			var sx: float = lerpf(-HALF_X - 1.5, HALF_X + 1.5, float(s_i) / float(seats - 1)) + rng.randf_range(-0.25, 0.25)
			_crowd_base.append({"pos": Vector3(sx, y + 1.15, z_n), "phase": rng.randf() * TAU, "yaw": 0.0})
			crowd_col_list.append(crowd_colors[rng.randi() % crowd_colors.size()])

	# Atap kanopi modern di atas tribun utara
	var canopy := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(HALF_X * 2.0 + 8.0, 0.45, 9.5)
	canopy.mesh = cm
	canopy.position = Vector3(0, 9.4, -(HALF_Z + 7.2))
	canopy.rotation_degrees.x = 12.0
	canopy.material_override = roof_mat
	add_child(canopy)

	# Tribun Kiri (-X) & Kanan (+X) di belakang kedua gawang
	for side_x in [-1.0, 1.0]:
		for tier in range(3):
			var y: float = 1.4 + float(tier) * 1.5
			var xx: float = side_x * (HALF_X + 5.6 + float(tier) * 2.1)
			var st := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(2.0, 1.35, HALF_Z * 2.0 + 4.0)
			st.mesh = sm
			st.position = Vector3(xx, y, 0.0)
			st.material_override = concrete
			add_child(st)
			var seats_z: int = 20
			for sz_i in range(seats_z):
				if rng.randf() < 0.18:
					continue
				var sz_p: float = lerpf(-HALF_Z, HALF_Z, float(sz_i) / float(seats_z - 1))
				_crowd_base.append({"pos": Vector3(xx, y + 1.15, sz_p), "phase": rng.randf() * TAU, "yaw": -side_x * PI * 0.5})
				crowd_col_list.append(col_a if side_x < 0.0 else col_b)

	# Render semua penonton dalam 1 draw call (MultiMeshInstance3D = 60 FPS mulus di Android!)
	if not _crowd_base.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = _crowd_base.size()
		var cap := CapsuleMesh.new()
		cap.radius = 0.42
		cap.height = 1.25
		cap.radial_segments = 8
		cap.rings = 3
		mm.mesh = cap
		for i in range(_crowd_base.size()):
			var e: Dictionary = _crowd_base[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(e["yaw"])), e["pos"]))
			mm.set_instance_color(i, crowd_col_list[i])
		_crowd_mmi = MultiMeshInstance3D.new()
		_crowd_mmi.multimesh = mm
		var cmat := StandardMaterial3D.new()
		cmat.vertex_color_use_as_albedo = true
		cmat.vertex_color_is_srgb = true
		cmat.roughness = 0.55
		_crowd_mmi.material_override = cmat
		add_child(_crowd_mmi)

func _build_floodlights() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.26, 0.30, 0.38)
	pole_mat.metallic = 0.65
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.98, 0.90)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.96, 0.84)
	lamp_mat.emission_energy_multiplier = 2.6

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var fx: float = sx * (HALF_X + 9.5)
			var fz: float = sz * (HALF_Z + 8.5)
			var pole := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.35
			pm.bottom_radius = 0.55
			pm.height = 16.0
			pole.mesh = pm
			pole.position = Vector3(fx, 8.0, fz)
			pole.material_override = pole_mat
			add_child(pole)

			var head := MeshInstance3D.new()
			var hm := BoxMesh.new()
			hm.size = Vector3(3.6, 1.8, 0.8)
			head.mesh = hm
			head.position = Vector3(fx, 16.0, fz)
			head.look_at_from_position(Vector3(fx, 16.0, fz), Vector3.ZERO, Vector3.UP)
			head.material_override = lamp_mat
			add_child(head)

func _add_line_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)

func _build_goal(gx: float, glow_col: Color, out_dir: float) -> void:
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = glow_col
	gmat.emission_enabled = true
	gmat.emission = glow_col
	gmat.emission_energy_multiplier = 1.4
	for gz in [-GOAL_HALF_Z, GOAL_HALF_Z]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.28
		cm.height = 4.6
		post.mesh = cm
		post.position = Vector3(gx, 2.3, gz)
		post.material_override = gmat
		add_child(post)
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.45, GOAL_HALF_Z * 2.0 + 0.5)
	bar.mesh = bm
	bar.position = Vector3(gx, 4.5, 0)
	bar.material_override = gmat
	add_child(bar)
	# Jaring gawang 3D semi-transparan
	var net := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(3.2, 4.4, GOAL_HALF_Z * 2.0)
	net.mesh = nm
	net.position = Vector3(gx + out_dir * 1.65, 2.2, 0.0)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(0.95, 0.98, 1.0, 0.22)
	nmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	nmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.material_override = nmat
	add_child(net)

func _build_ball() -> void:
	_ball_node = Node3D.new()
	add_child(_ball_node)
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = BALL_RADIUS
	sph.height = BALL_RADIUS * 2.0
	sph.radial_segments = 20
	sph.rings = 14
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.86, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.10)
	mat.emission_energy_multiplier = 0.95
	mat.roughness = 0.25
	mi.material_override = mat
	_ball_node.add_child(mi)

func _spawn_teams() -> void:
	_players.clear()
	var pal_a: Dictionary = TeamColors.palette(player_color_idx)
	var pal_b: Dictionary = TeamColors.palette(enemy_color_idx)
	# Formasi Futsal 5v5: Pivot (depan), Flank L, Flank R, Anchor (bek), GK (kiper)
	var specs: Array = [
		{"team": 0, "role": "pivot",   "is_p": true,  "pos": Vector3(-6.5, 0, 0.0)},
		{"team": 0, "role": "flank_l", "is_p": false, "pos": Vector3(-11.5, 0, -9.5)},
		{"team": 0, "role": "flank_r", "is_p": false, "pos": Vector3(-11.5, 0, 9.5)},
		{"team": 0, "role": "anchor",  "is_p": false, "pos": Vector3(-19.0, 0, 0.0)},
		{"team": 0, "role": "gk",      "is_p": false, "pos": Vector3(-28.5, 0, 0.0)},

		{"team": 1, "role": "pivot",   "is_p": false, "pos": Vector3(6.5, 0, 0.0)},
		{"team": 1, "role": "flank_l", "is_p": false, "pos": Vector3(11.5, 0, -9.5)},
		{"team": 1, "role": "flank_r", "is_p": false, "pos": Vector3(11.5, 0, 9.5)},
		{"team": 1, "role": "anchor",  "is_p": false, "pos": Vector3(19.0, 0, 0.0)},
		{"team": 1, "role": "gk",      "is_p": false, "pos": Vector3(28.5, 0, 0.0)},
	]
	for sp in specs:
		var t: int = int(sp["team"])
		var pal: Dictionary = pal_a if t == 0 else pal_b
		var root := Node3D.new()
		root.position = sp["pos"]
		add_child(root)
		if BuddyModel != null:
			var b := BuddyModel.instantiate()
			b.rotation.y = PI
			_apply_team_mats(b, pal["main"], pal["plate"], pal["glow"])
			root.add_child(b)
		if bool(sp["is_p"]):
			var ring := MeshInstance3D.new()
			var rt := TorusMesh.new()
			rt.inner_radius = 0.9
			rt.outer_radius = 1.1
			ring.mesh = rt
			ring.position = Vector3(0, 0.1, 0)
			var rm := StandardMaterial3D.new()
			rm.albedo_color = Color(1.0, 0.86, 0.16)
			rm.emission_enabled = true
			rm.emission = Color(1.0, 0.82, 0.14)
			rm.emission_energy_multiplier = 1.4
			ring.material_override = rm
			root.add_child(ring)
		_players.append({
			"node": root,
			"home": sp["pos"],
			"pos": sp["pos"],
			"yaw": PI * 0.5 if t == 0 else -PI * 0.5,
			"team": t,
			"role": String(sp["role"]),
			"is_player": bool(sp["is_p"]),
			"dash_cd": 0.0,
			"kick_cd": 0.0,
		})

func _apply_team_mats(node: Node, tcol: Color, pcol: Color, gcol: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.mesh.surface_get_material(s)
				if m == null:
					continue
				if m.resource_name.contains("TeamColor"):
					var d1 := StandardMaterial3D.new()
					d1.albedo_color = tcol
					mi.set_surface_override_material(s, d1)
				elif m.resource_name.contains("Plate"):
					var d2 := StandardMaterial3D.new()
					d2.albedo_color = pcol
					mi.set_surface_override_material(s, d2)
				elif m.resource_name.contains("Glow"):
					var d3 := StandardMaterial3D.new()
					d3.albedo_color = gcol
					d3.emission_enabled = true
					d3.emission = gcol
					d3.emission_energy_multiplier = 1.4
					mi.set_surface_override_material(s, d3)
	for ch in node.get_children():
		_apply_team_mats(ch, tcol, pcol, gcol)

func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 360.0
	add_child(_cam)
	_cam.current = true
	_cam.position = Vector3(0, 28.0, 31.0)
	_cam.look_at(Vector3.ZERO, Vector3.UP)

func _reset_kickoff() -> void:
	_ball_pos = Vector3(0.0, BALL_RADIUS, 0.0)
	_ball_vel = Vector3.ZERO
	_ball_node.position = _ball_pos
	for p in _players:
		p["pos"] = p["home"]
		p["yaw"] = PI * 0.5 if int(p["team"]) == 0 else -PI * 0.5
		var nd: Node3D = p["node"]
		nd.position = p["pos"]
		nd.rotation.y = float(p["yaw"])

func _kick_ball_from(p: Dictionary, power: float) -> void:
	var b2 := Vector2(_ball_pos.x, _ball_pos.z)
	var p2 := Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z)
	if b2.distance_to(p2) < BALL_RADIUS + 2.4:
		var dir2: Vector2 = (b2 - p2).normalized()
		if dir2.length_squared() < 0.01:
			dir2 = Vector2(sin(float(p["yaw"])), cos(float(p["yaw"])))
		_ball_vel = Vector3(dir2.x * power, 0.0, dir2.y * power)
		_play_sfx("build", 0.3)

func _pick_team_chaser(team_id: int) -> Dictionary:
	# Pilih 1 AI outfield terdekat ke bola agar tidak keroyokan;
	# di Tim Kamu, jika User sudah dekat bola (< 4.8m), rekan AI buka ruang & siap terima umpan!
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)
	if team_id == 0:
		var user_p: Dictionary = _players[0]
		if (user_p["pos"] as Vector3).distance_to(b_xz) < 4.8:
			return {}
	var best: Dictionary = {}
	var best_d: float = INF
	for p in _players:
		if int(p["team"]) != team_id or bool(p["is_player"]) or String(p["role"]) == "gk":
			continue
		var d: float = (p["pos"] as Vector3).distance_squared_to(b_xz)
		if d < best_d:
			best_d = d
			best = p
	return best

func _find_forward_teammate(passer: Dictionary) -> Dictionary:
	var t: int = int(passer["team"])
	var dir_x: float = 1.0 if t == 0 else -1.0
	var px: float = (passer["pos"] as Vector3).x
	var best: Dictionary = {}
	var best_score: float = -999.0
	for p in _players:
		if int(p["team"]) != t or p == passer or String(p["role"]) == "gk":
			continue
		var mx: float = (p["pos"] as Vector3).x
		var advance: float = (mx - px) * dir_x
		if advance < 2.0:
			continue
		# Prioritaskan mengumpan ke User (KAMU) jika terbuka di depan!
		var score: float = advance + (10.0 if bool(p["is_player"]) else 0.0)
		if score > best_score:
			best_score = score
			best = p
	return best

func _process(delta: float) -> void:
	_crowd_t += delta
	if _crowd_mmi != null and not _crowd_base.is_empty():
		var cheering: bool = (_goal_pause > 0.0)
		var spd: float = 11.0 if cheering else 3.2
		var amp: float = 0.65 if cheering else 0.14
		var mm: MultiMesh = _crowd_mmi.multimesh
		for i in range(_crowd_base.size()):
			var e: Dictionary = _crowd_base[i]
			var bp: Vector3 = e["pos"]
			var bounce: float = absf(sin(_crowd_t * spd + float(e["phase"]))) * amp
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(e["yaw"])), bp + Vector3(0.0, bounce, 0.0)))
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0 and _banner_lbl != null:
			_banner_lbl.visible = false
	if _match_over:
		return
	if _goal_pause > 0.0:
		_goal_pause -= delta
		if _goal_pause <= 0.0:
			_reset_kickoff()
		return

	_time_left = maxf(0.0, _time_left - delta)
	if _time_left <= 0.0:
		_finish_match()
		return

	var move_in := _joy_vec
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_in.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_in.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_in.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_in.x += 1.0
	if move_in.length() > 1.0:
		move_in = move_in.normalized()

	var ally_spd: float = 10.2
	var enemy_spd: float = (8.0 if difficulty == "easy" else (10.8 if difficulty == "hard" else 9.4)) + float(cup_round - 1) * 0.45
	var chaser_a: Dictionary = _pick_team_chaser(0)
	var chaser_b: Dictionary = _pick_team_chaser(1)
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)

	for p in _players:
		p["dash_cd"] = maxf(0.0, float(p["dash_cd"]) - delta)
		p["kick_cd"] = maxf(0.0, float(p["kick_cd"]) - delta)
		var pos: Vector3 = p["pos"]
		var vel := Vector3.ZERO
		var team: int = int(p["team"])
		var atk_dir: float = 1.0 if team == 0 else -1.0
		var enemy_goal_x: float = HALF_X * atk_dir
		var own_goal_x: float = -HALF_X * atk_dir

		if bool(p["is_player"]):
			vel = Vector3(move_in.x, 0.0, move_in.y) * 11.2
			if Input.is_key_pressed(KEY_SPACE) and float(p["kick_cd"]) <= 0.0:
				p["kick_cd"] = 0.40
				_kick_ball_from(p, 30.0)
		else:
			var role: String = String(p["role"])
			var spd: float = ally_spd if team == 0 else enemy_spd
			var is_chaser: bool = (p == chaser_a) if team == 0 else (p == chaser_b)
			var target: Vector3 = pos

			if role == "gk":
				# Kiper menjaga gawang & menyapu bola keluar jika masuk kotak penalti
				var in_box: bool = absf(_ball_pos.x - own_goal_x) < 10.0 and absf(_ball_pos.z) < 9.5
				if in_box:
					target = b_xz
					if pos.distance_to(b_xz) < 2.6 and float(p["kick_cd"]) <= 0.0:
						p["kick_cd"] = 0.85
						var clear_dir := Vector3(atk_dir, 0.0, randf_range(-0.35, 0.35)).normalized()
						_ball_vel = clear_dir * 29.0
						_play_sfx("build", -2.0)
				else:
					target = Vector3(own_goal_x + atk_dir * 3.2, 0.0, clampf(_ball_pos.z * 0.82, -GOAL_HALF_Z + 0.8, GOAL_HALF_Z - 0.8))
			elif is_chaser:
				# Posisi di BELAKANG bola menghadap gawang lawan (anti gol bunuh diri!)
				var to_goal := Vector3(enemy_goal_x, 0.0, clampf(_ball_pos.z * 0.35, -3.6, 3.6)) - b_xz
				var dir_g: Vector3 = to_goal.normalized()
				var approach_pt: Vector3 = b_xz - dir_g * 1.65
				# Cek apakah sudah berada di sisi belakang bola untuk menembak/mengumpan
				var behind_ok: bool = ((b_xz.x - pos.x) * atk_dir) > -0.3
				target = b_xz if (behind_ok and pos.distance_to(b_xz) < 3.4) else approach_pt
				if pos.distance_to(b_xz) < 2.55 and float(p["kick_cd"]) <= 0.0 and behind_ok:
					p["kick_cd"] = 0.75
					var dist_to_goal: float = absf(enemy_goal_x - b_xz.x)
					if dist_to_goal < 24.0:
						# Tembakan keras ke sudut gawang lawan!
						var aim_z: float = -3.4 if _ball_pos.z > 0.0 else 3.4
						var shot_dir: Vector3 = (Vector3(enemy_goal_x, 0.0, aim_z) - b_xz).normalized()
						_ball_vel = shot_dir * (27.5 + float(cup_round) * 1.5)
						_play_sfx("build", -2.0)
					else:
						# Umpan terobosan ke rekan/User di depan!
						var mate: Dictionary = _find_forward_teammate(p)
						if not mate.is_empty():
							var pass_t: Vector3 = (mate["pos"] as Vector3) + Vector3(atk_dir * 3.0, 0.0, 0.0)
							_ball_vel = (pass_t - b_xz).normalized() * 23.0
							_play_sfx("switch", -3.0)
						else:
							_ball_vel = dir_g * 24.0
							_play_sfx("switch", -4.0)
			else:
				# Formasi taktis futsal dinamis mengikuti posisi bola (buka ruang & jaga pertahanan)
				if role == "flank_l":
					target = Vector3(clampf(_ball_pos.x + atk_dir * 7.5, -HALF_X + 6.0, HALF_X - 5.0), 0.0, -11.5)
				elif role == "flank_r":
					target = Vector3(clampf(_ball_pos.x + atk_dir * 7.5, -HALF_X + 6.0, HALF_X - 5.0), 0.0, 11.5)
				elif role == "anchor":
					target = Vector3(clampf(_ball_pos.x - atk_dir * 10.5, -HALF_X + 7.5, HALF_X - 7.5), 0.0, clampf(_ball_pos.z * 0.55, -7.5, 7.5))
				else:
					target = Vector3(clampf(_ball_pos.x + atk_dir * 9.0, -HALF_X + 6.0, HALF_X - 5.0), 0.0, clampf(-_ball_pos.z * 0.4, -7.0, 7.0))

			var to_t: Vector3 = target - pos
			to_t.y = 0.0
			if to_t.length() > 0.7:
				vel = to_t.normalized() * spd

		pos += vel * delta
		pos.x = clampf(pos.x, -HALF_X + 1.0, HALF_X - 1.0)
		pos.z = clampf(pos.z, -HALF_Z + 1.0, HALF_Z - 1.0)
		if vel.length_squared() > 0.05:
			p["yaw"] = atan2(vel.x, vel.z)
		p["pos"] = pos

	# Anti-tumpuk antar pemain
	for i in range(_players.size()):
		for j in range(i + 1, _players.size()):
			var pa: Vector3 = _players[i]["pos"]
			var pb: Vector3 = _players[j]["pos"]
			var d2 := Vector2(pb.x - pa.x, pb.z - pa.z)
			var dist: float = d2.length()
			if dist > 0.01 and dist < 1.85:
				var push := d2 / dist * (1.85 - dist) * 0.5
				pa.x -= push.x
				pa.z -= push.y
				pb.x += push.x
				pb.z += push.y
				_players[i]["pos"] = pa
				_players[j]["pos"] = pb

	# Sinkronkan visual pemain & dorong bola saat bersentuhan
	for p in _players:
		var pos: Vector3 = p["pos"]
		var nd: Node3D = p["node"]
		nd.position = pos
		nd.rotation.y = float(p["yaw"])
		var diff_b := Vector2(_ball_pos.x - pos.x, _ball_pos.z - pos.z)
		var d_b: float = diff_b.length()
		var min_d: float = BALL_RADIUS + 0.95
		if d_b > 0.001 and d_b < min_d:
			var n2: Vector2 = diff_b / d_b
			_ball_pos.x = pos.x + n2.x * min_d
			_ball_pos.z = pos.z + n2.y * min_d
			var push_spd: float = 14.5 if bool(p["is_player"]) else 12.5
			_ball_vel.x = n2.x * push_spd
			_ball_vel.z = n2.y * push_spd

	# Fisika bola: gerak, gesekan, pantulan dinding, & deteksi GOL!
	_ball_pos += _ball_vel * delta
	_ball_vel *= pow(0.35, delta)
	if absf(_ball_pos.z) > HALF_Z - BALL_RADIUS:
		_ball_pos.z = signf(_ball_pos.z) * (HALF_Z - BALL_RADIUS)
		_ball_vel.z = -_ball_vel.z * 0.84
		_play_sfx("drop", -5.0)
	if absf(_ball_pos.x) > HALF_X - BALL_RADIUS:
		if absf(_ball_pos.z) < GOAL_HALF_Z:
			if _ball_pos.x > 0.0:
				_score_a += 1
				_show_banner("GOOOAL!! TIM KAMU MENCETAK GOL! (%d - %d)" % [_score_a, _score_b])
				_play_sfx("victory", 0.5)
			else:
				_score_b += 1
				_show_banner("LAWAN MENCETAK GOL! (%d - %d)" % [_score_a, _score_b])
				_play_sfx("explosion", 0.3)
			_goal_pause = 2.0
		else:
			_ball_pos.x = signf(_ball_pos.x) * (HALF_X - BALL_RADIUS)
			_ball_vel.x = -_ball_vel.x * 0.84
			_play_sfx("drop", -5.0)

	_ball_node.position = _ball_pos
	_ball_node.rotation.x += _ball_vel.z * delta * 0.45
	_ball_node.rotation.z -= _ball_vel.x * delta * 0.45

	var focus: Vector3 = (_players[0]["pos"] as Vector3).lerp(_ball_pos, 0.50)
	_cam.position = _cam.position.lerp(Vector3(focus.x * 0.65, 27.0, focus.z * 0.45 + 27.5), minf(1.0, 5.5 * delta))
	_cam.look_at(Vector3(focus.x * 0.75, 0.8, focus.z * 0.55), Vector3.UP)

	_update_hud()

func _finish_match() -> void:
	_match_over = true
	var won: bool = _score_a >= _score_b
	_play_sfx("victory" if won else "defeat", 1.0)
	if is_tournament and won and cup_round < 3:
		_end_title.text = "LOLOS KE %s!" % String(ROUND_NAMES[cup_round + 1])
		_end_sub.text = "Skor Akhir: %d - %d\nLanjutkan ke babak berikutnya!" % [_score_a, _score_b]
		_next_btn.text = "LANJUT BABAK %d ▶" % (cup_round + 1)
		_next_btn.visible = true
	elif is_tournament and won and cup_round == 3:
		var prog: Dictionary = SurvivalLobby.load_progress()
		prog["cup_trophies"] = int(prog.get("cup_trophies", 0)) + 1
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(prog))
			f.close()
		_end_title.text = "🏆 JUARA PIALA EMAS FUTSAL!"
		_end_sub.text = "Skor Final: %d - %d\nTotal Piala Kamu: %d 🏆" % [_score_a, _score_b, int(prog["cup_trophies"])]
		_next_btn.visible = false
	else:
		_end_title.text = "KEMENANGAN! (%d - %d)" % [_score_a, _score_b] if won else "KALAH (%d - %d)" % [_score_a, _score_b]
		_end_sub.text = "Coba lagi dan rebut Piala Emas!"
		_next_btn.visible = false
	_end_overlay.visible = true

func _update_hud() -> void:
	_score_lbl.text = "KAMU  %d  -  %d  LAWAN" % [_score_a, _score_b]
	var mins: int = int(_time_left) / 60
	var secs: int = int(_time_left) % 60
	_timer_lbl.text = "%02d:%02d" % [mins, secs]
	_round_lbl.text = String(ROUND_NAMES[cup_round]) if is_tournament else "FUTSAL 5v5"

func _make_box(bg: Color, r: int, border: Color = Color(0.05, 0.08, 0.14), bw: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	return sb

func _hud_lbl(txt: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	l.add_theme_constant_override("outline_size", 5)
	return l

func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 15
	add_child(_canvas)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.add_child(root)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_right = -18
	top.offset_top = 14
	top.offset_bottom = 66
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)

	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.90), 18, Color(1.0, 0.80, 0.14), 3))
	top.add_child(board)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 18)
	board.add_child(bh)
	_round_lbl = _hud_lbl("PEREMPAT FINAL", 16, Color(0.22, 0.92, 1.0))
	_score_lbl = _hud_lbl("KAMU  0  -  0  LAWAN", 24, Color(1.0, 0.86, 0.16))
	_timer_lbl = _hud_lbl("02:00", 22, Color(0.96, 0.98, 1.0))
	for lb in [_round_lbl, _score_lbl, _timer_lbl]:
		bh.add_child(lb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var exit_btn := Button.new()
	exit_btn.text = "◀ Lobi"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.custom_minimum_size = Vector2(114, 46)
	exit_btn.add_theme_font_size_override("font_size", 18)
	exit_btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.30, 0.44, 0.92), 18))
	exit_btn.pressed.connect(func(): exit_requested.emit())
	top.add_child(exit_btn)

	_banner_lbl = _hud_lbl("", 28, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -320
	_banner_lbl.offset_right = 320
	_banner_lbl.offset_top = 80
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	# Virtual Joystick Kiri Bawah
	_joy_bg = Panel.new()
	_joy_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_bg.offset_left = 36
	_joy_bg.offset_bottom = -28
	_joy_bg.offset_top = -176
	_joy_bg.offset_right = 184
	_joy_bg.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.14, 0.26, 0.55), 74, Color(0.22, 0.86, 1.0, 0.7), 3))
	root.add_child(_joy_bg)
	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(58, 58)
	_joy_knob.position = Vector2(45, 45)
	_joy_knob.add_theme_stylebox_override("panel", _make_box(Color(0.22, 0.86, 1.0, 0.90), 29, Color(1, 1, 1), 3))
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_bg.add_child(_joy_knob)
	_joy_bg.gui_input.connect(_on_joy_input)

	# Tombol Tendang & Dash Kanan Bawah
	var act := HBoxContainer.new()
	act.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	act.offset_right = -28
	act.offset_bottom = -28
	act.offset_left = -280
	act.offset_top = -146
	act.add_theme_constant_override("separation", 16)
	root.add_child(act)

	var dash_btn := Button.new()
	dash_btn.text = "DASH\n⚡"
	dash_btn.focus_mode = Control.FOCUS_NONE
	dash_btn.custom_minimum_size = Vector2(106, 106)
	dash_btn.add_theme_font_size_override("font_size", 20)
	dash_btn.add_theme_stylebox_override("normal", _make_box(Color(0.18, 0.62, 0.96, 0.90), 53, Color(1, 1, 1), 4))
	dash_btn.pressed.connect(func():
		var p: Dictionary = _players[0]
		if float(p["dash_cd"]) <= 0.0:
			var d := Vector3(sin(float(p["yaw"])), 0.0, cos(float(p["yaw"])))
			p["pos"] = (p["pos"] as Vector3) + d * 4.8
			p["dash_cd"] = 1.6
			_play_sfx("switch", 0.5)
	)
	act.add_child(dash_btn)

	var kick_btn := Button.new()
	kick_btn.text = "TENDANG\n⚽"
	kick_btn.focus_mode = Control.FOCUS_NONE
	kick_btn.custom_minimum_size = Vector2(126, 118)
	kick_btn.add_theme_font_size_override("font_size", 19)
	kick_btn.add_theme_stylebox_override("normal", _make_box(Color(0.14, 0.82, 0.44, 0.92), 59, Color(1.0, 0.86, 0.16), 4))
	kick_btn.pressed.connect(func():
		var p: Dictionary = _players[0]
		if float(p["kick_cd"]) <= 0.0:
			p["kick_cd"] = 0.38
			_kick_ball_from(p, 30.0)
	)
	act.add_child(kick_btn)

	# Overlay Akhir Babak / Juara
	_end_overlay = CenterContainer.new()
	_end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.visible = false
	root.add_child(_end_overlay)
	var ep := PanelContainer.new()
	ep.custom_minimum_size = Vector2(540, 0)
	ep.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.13, 0.25, 0.96), 26, Color(1.0, 0.80, 0.14), 5))
	_end_overlay.add_child(ep)
	var em := MarginContainer.new()
	em.add_theme_constant_override("margin_left", 24)
	em.add_theme_constant_override("margin_right", 24)
	em.add_theme_constant_override("margin_top", 22)
	em.add_theme_constant_override("margin_bottom", 22)
	ep.add_child(em)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 14)
	em.add_child(ev)
	_end_title = _hud_lbl("SELESAI", 30, Color(1.0, 0.82, 0.16))
	ev.add_child(_end_title)
	_end_sub = _hud_lbl("", 18, Color(0.95, 0.97, 1.0))
	ev.add_child(_end_sub)
	var ebtns := HBoxContainer.new()
	ebtns.alignment = BoxContainer.ALIGNMENT_CENTER
	ebtns.add_theme_constant_override("separation", 12)
	ev.add_child(ebtns)

	_next_btn = Button.new()
	_next_btn.text = "LANJUT BABAK ▶"
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.custom_minimum_size = Vector2(180, 54)
	_next_btn.add_theme_font_size_override("font_size", 17)
	_next_btn.add_theme_stylebox_override("normal", _make_box(Color(1.0, 0.56, 0.12), 20))
	_next_btn.visible = false
	_next_btn.pressed.connect(func():
		cup_round = mini(3, cup_round + 1)
		_score_a = 0
		_score_b = 0
		_time_left = MATCH_SECONDS
		_match_over = false
		_end_overlay.visible = false
		_reset_kickoff()
		_show_banner("%s — FUTSAL 5v5 KICK OFF!" % String(ROUND_NAMES[cup_round]))
	)
	ebtns.add_child(_next_btn)

	var retry := Button.new()
	retry.text = "MAIN LAGI ▶"
	retry.focus_mode = Control.FOCUS_NONE
	retry.custom_minimum_size = Vector2(160, 54)
	retry.add_theme_font_size_override("font_size", 17)
	retry.add_theme_stylebox_override("normal", _make_box(Color(0.14, 0.82, 0.44), 20))
	retry.pressed.connect(func(): restart_requested.emit())
	ebtns.add_child(retry)

	var lob := Button.new()
	lob.text = "LOBI"
	lob.focus_mode = Control.FOCUS_NONE
	lob.custom_minimum_size = Vector2(120, 54)
	lob.add_theme_font_size_override("font_size", 17)
	lob.add_theme_stylebox_override("normal", _make_box(Color(0.26, 0.34, 0.48), 20))
	lob.pressed.connect(func(): exit_requested.emit())
	ebtns.add_child(lob)

func _on_joy_input(ev: InputEvent) -> void:
	var ctr := _joy_bg.size * 0.5
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed and _joy_touch_id == -1:
			_joy_touch_id = st.index
			_update_joy(st.position - ctr)
		elif not st.pressed and st.index == _joy_touch_id:
			_joy_touch_id = -1
			_reset_joy()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			_update_joy(sd.position - ctr)
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_joy_touch_id = 99
				_update_joy(mb.position - ctr)
			else:
				_joy_touch_id = -1
				_reset_joy()
	elif ev is InputEventMouseMotion and _joy_touch_id == 99:
		_update_joy((ev as InputEventMouseMotion).position - ctr)

func _update_joy(delta_v: Vector2) -> void:
	var max_r: float = 52.0
	var clamped: Vector2 = delta_v.limit_length(max_r)
	_joy_vec = clamped / max_r
	_joy_knob.position = _joy_bg.size * 0.5 + clamped - _joy_knob.size * 0.5

func _reset_joy() -> void:
	_joy_vec = Vector2.ZERO
	_joy_knob.position = _joy_bg.size * 0.5 - _joy_knob.size * 0.5
