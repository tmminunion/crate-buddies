extends Node3D
# Mode CUP BALL 3v3 (Sepak Bola Arcade ala Brawl Ball / Rocket League + Turnamen 3 Babak).

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")

signal exit_requested
signal restart_requested

const HALF_X: float = 28.0
const HALF_Z: float = 17.0
const GOAL_HALF_Z: float = 5.2
const BALL_RADIUS: float = 1.45
const MATCH_SECONDS: float = 120.0
const SAVE_PATH: String = "user://cup_progress.json"

const ROUND_NAMES: Array = ["", "PEREMPAT FINAL", "SEMIFINAL", "FINAL PIALA EMAS"]
const PITCH_THEMES: Dictionary = {
	"island": Color(0.18, 0.56, 0.24),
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
var _players: Array = []     # {node, pos, yaw, team, role, is_player, dash_cd, kick_cd}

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
	_show_banner(("%s — KICK OFF!" % String(ROUND_NAMES[cup_round])) if is_tournament else "CUP BALL 3v3 — KICK OFF!")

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
	var pitch := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector2(HALF_X * 2.0 + 4.0, HALF_Z * 2.0 + 4.0).x * Vector3(1, 0, 0) + Vector3(0, 0.5, HALF_Z * 2.0 + 4.0)
	pitch.mesh = pm
	pitch.position = Vector3(0, -0.25, 0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = turf_col
	pmat.roughness = 0.85
	pitch.material_override = pmat
	add_child(pitch)

	# Garis tengah & lingkaran tengah putih
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.96, 0.98, 1.0)
	var mid_l := MeshInstance3D.new()
	var mlm := BoxMesh.new()
	mlm.size = Vector3(0.35, 0.05, HALF_Z * 2.0)
	mid_l.mesh = mlm
	mid_l.position = Vector3(0, 0.03, 0)
	mid_l.material_override = line_mat
	add_child(mid_l)

	var mid_c := MeshInstance3D.new()
	var mct := TorusMesh.new()
	mct.inner_radius = 4.6
	mct.outer_radius = 4.95
	mct.rings = 40
	mid_c.mesh = mct
	mid_c.position = Vector3(0, 0.05, 0)
	mid_c.material_override = line_mat
	add_child(mid_c)

	# Dinding pantul lapangan
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.14, 0.20, 0.34)
	wall_mat.roughness = 0.45
	for sz in [-HALF_Z - 0.5, HALF_Z + 0.5]:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(HALF_X * 2.0 + 1.0, 2.2, 0.9)
		w.mesh = wm
		w.position = Vector3(0, 1.1, sz)
		w.material_override = wall_mat
		add_child(w)

	# Gawang Kiri (Tim Kamu) & Gawang Kanan (Tim Lawan)
	var pal_a: Dictionary = TeamColors.palette(player_color_idx)
	var pal_b: Dictionary = TeamColors.palette(enemy_color_idx)
	_build_goal(-HALF_X, pal_a["glow"])
	_build_goal(HALF_X, pal_b["glow"])

func _build_goal(gx: float, glow_col: Color) -> void:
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
	var specs: Array = [
		{"team": 0, "role": "striker", "is_p": true, "pos": Vector3(-7.0, 0, 0.0)},
		{"team": 0, "role": "wing", "is_p": false, "pos": Vector3(-13.0, 0, -6.5)},
		{"team": 0, "role": "gk", "is_p": false, "pos": Vector3(-22.5, 0, 0.0)},
		{"team": 1, "role": "striker", "is_p": false, "pos": Vector3(7.0, 0, 0.0)},
		{"team": 1, "role": "wing", "is_p": false, "pos": Vector3(13.0, 0, 6.5)},
		{"team": 1, "role": "gk", "is_p": false, "pos": Vector3(22.5, 0, 0.0)},
	]
	for sp in specs:
		var t: int = int(sp["team"])
		var pal: Dictionary = pal_a if t == 0 else pal_b
		var root := Node3D.new()
		root.position = sp["pos"]
		add_child(root)
		if BuddyModel != null:
			var b := BuddyModel.instantiate()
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
	_cam.fov = 45.0
	_cam.far = 350.0
	add_child(_cam)
	_cam.current = true
	_cam.position = Vector3(0, 26.0, 28.0)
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
	if b2.distance_to(p2) < BALL_RADIUS + 2.2:
		var dir2: Vector2 = (b2 - p2).normalized()
		if dir2.length_squared() < 0.01:
			dir2 = Vector2(sin(float(p["yaw"])), cos(float(p["yaw"])))
		_ball_vel = Vector3(dir2.x * power, 0.0, dir2.y * power)
		_play_sfx("build", 0.3)

func _process(delta: float) -> void:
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

	# Input player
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

	var ai_spd: float = (7.2 if difficulty == "easy" else (10.4 if difficulty == "hard" else 8.8)) + float(cup_round - 1) * 0.6

	for p in _players:
		p["dash_cd"] = maxf(0.0, float(p["dash_cd"]) - delta)
		p["kick_cd"] = maxf(0.0, float(p["kick_cd"]) - delta)
		var pos: Vector3 = p["pos"]
		var vel := Vector3.ZERO
		var team: int = int(p["team"])

		if bool(p["is_player"]):
			vel = Vector3(move_in.x, 0.0, move_in.y) * 10.6
			if Input.is_key_pressed(KEY_SPACE) and float(p["kick_cd"]) <= 0.0:
				p["kick_cd"] = 0.45
				_kick_ball_from(p, 28.0)
		else:
			var role: String = String(p["role"])
			var goal_x: float = HALF_X if team == 0 else -HALF_X
			var target := Vector3(_ball_pos.x, 0.0, _ball_pos.z)
			if role == "gk":
				var own_x: float = -HALF_X + 3.8 if team == 0 else HALF_X - 3.8
				target = Vector3(own_x, 0.0, clampf(_ball_pos.z * 0.75, -GOAL_HALF_Z, GOAL_HALF_Z))
			elif role == "wing":
				# Posisi di belakang bola menghadap gawang lawan
				var dir_to_g: float = 1.0 if team == 0 else -1.0
				target = Vector3(clampf(_ball_pos.x - dir_to_g * 3.5, -HALF_X + 2.0, HALF_X - 2.0), 0.0, clampf(_ball_pos.z + (4.0 if team == 0 else -4.0), -HALF_Z + 2.0, HALF_Z - 2.0))
			else:
				# Striker mengejar bola & menendang ke arah gawang lawan
				var dir_g: Vector3 = (Vector3(goal_x, 0.0, 0.0) - Vector3(_ball_pos.x, 0.0, _ball_pos.z)).normalized()
				target = Vector3(_ball_pos.x, 0.0, _ball_pos.z) - dir_g * 1.4
				if pos.distance_to(Vector3(_ball_pos.x, 0.0, _ball_pos.z)) < 2.6 and float(p["kick_cd"]) <= 0.0:
					p["kick_cd"] = 1.1
					_ball_vel = dir_g * (22.0 + float(cup_round) * 2.0)
					_play_sfx("switch", -4.0)

			var to_t: Vector3 = target - pos
			to_t.y = 0.0
			if to_t.length() > 0.6:
				vel = to_t.normalized() * ai_spd

		pos += vel * delta
		pos.x = clampf(pos.x, -HALF_X + 1.0, HALF_X - 1.0)
		pos.z = clampf(pos.z, -HALF_Z + 1.0, HALF_Z - 1.0)
		if vel.length_squared() > 0.05:
			p["yaw"] = atan2(vel.x, vel.z)
		p["pos"] = pos
		var nd: Node3D = p["node"]
		nd.position = pos
		nd.rotation.y = float(p["yaw"])

		# Dorong bola saat bersentuhan
		var diff_b := Vector2(_ball_pos.x - pos.x, _ball_pos.z - pos.z)
		var d_b: float = diff_b.length()
		var min_d: float = BALL_RADIUS + 0.95
		if d_b > 0.001 and d_b < min_d:
			var n2: Vector2 = diff_b / d_b
			_ball_pos.x = pos.x + n2.x * min_d
			_ball_pos.z = pos.z + n2.y * min_d
			_ball_vel.x = n2.x * maxf(12.0, vel.length() * 1.55)
			_ball_vel.z = n2.y * maxf(12.0, vel.length() * 1.55)

	# Fisika bola: gerak, gesekan, pantulan dinding, & deteksi GOL!
	_ball_pos += _ball_vel * delta
	_ball_vel *= pow(0.32, delta)
	if absf(_ball_pos.z) > HALF_Z - BALL_RADIUS:
		_ball_pos.z = signf(_ball_pos.z) * (HALF_Z - BALL_RADIUS)
		_ball_vel.z = -_ball_vel.z * 0.82
		_play_sfx("drop", -5.0)
	if absf(_ball_pos.x) > HALF_X - BALL_RADIUS:
		if absf(_ball_pos.z) < GOAL_HALF_Z:
			# GOL!!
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
			_ball_vel.x = -_ball_vel.x * 0.82
			_play_sfx("drop", -5.0)

	_ball_node.position = _ball_pos
	_ball_node.rotation.x += _ball_vel.z * delta * 0.45
	_ball_node.rotation.z -= _ball_vel.x * delta * 0.45

	# Kamera menyorot titik tengah antara player & bola
	var focus: Vector3 = (_players[0]["pos"] as Vector3).lerp(_ball_pos, 0.45)
	_cam.position = _cam.position.lerp(Vector3(focus.x * 0.65, 24.5, focus.z * 0.45 + 25.0), minf(1.0, 5.5 * delta))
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
		# Simpan piala emas!
		var prog: Dictionary = SurvivalLobby.load_progress()
		prog["cup_trophies"] = int(prog.get("cup_trophies", 0)) + 1
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(prog))
			f.close()
		_end_title.text = "🏆 JUARA PIALA EMAS CUP BALL!"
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
	_round_lbl.text = String(ROUND_NAMES[cup_round]) if is_tournament else "QUICK MATCH"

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
			p["dash_cd"] = 1.8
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
			p["kick_cd"] = 0.40
			_kick_ball_from(p, 29.0)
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
		_show_banner("%s — KICK OFF!" % String(ROUND_NAMES[cup_round]))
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
