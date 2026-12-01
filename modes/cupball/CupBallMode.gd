extends Node3D

const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const BALL_TEX: Texture2D = preload("res://assets/arenas/soccer_ball.png")
const PITCH_TEX: Dictionary = {
	"island": preload("res://assets/arenas/pitch_island.png"),
	"canyon": preload("res://assets/arenas/pitch_canyon.png"),
	"factory": preload("res://assets/arenas/pitch_factory.png"),
	"arctic": preload("res://assets/arenas/pitch_arctic.png"),
}
# Mode CUP BALL 5v5 FUTSAL (Sepak Bola Futsal Arcade + AI Dinamis + Ganti Pemain + Fisika Tendang Sentuh).
# Formasi 5v5: 1 Kiper, 1 Anchor (Bek), 2 Flank (Sayap Kiri/Kanan), 1 Pivot/Striker.

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")
const UnifiedTouchPad = preload("res://scripts/UnifiedTouchPad.gd")
const QuickCommandBar = preload("res://scripts/QuickCommandBar.gd")

const MatchStatsScript = preload("res://scripts/MatchStats.gd")
signal exit_requested
signal restart_requested

const HALF_X: float = 32.0
const HALF_Z: float = 19.5
const GOAL_HALF_Z: float = 5.6
const BALL_RADIUS: float = 0.78
const BALL_GRAVITY: float = 28.0
const MATCH_SECONDS: float = 120.0
const SAVE_PATH: String = "user://cup_progress.json"

const ROUND_NAMES: Array = ["", "PEREMPAT FINAL", "SEMIFINAL", "FINAL PIALA EMAS"]
const ROLE_LABELS: Dictionary = {
	"pivot": "PIVOT",
	"flank_l": "SAYAP KIRI",
	"flank_r": "SAYAP KANAN",
	"anchor": "BEK",
	"gk": "KIPER",
}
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
var _players: Array = []     # {node, home, pos, vel, yaw, team, role, is_player, dash_cd, kick_cd, touch_cd, phase}
var _active_player_idx: int = 0
var _switch_visited: Array = []
var _switch_cycle_t: float = 0.0
var _auto_switch_cd: float = 0.0
var _cam_focus: Vector3 = Vector3.ZERO
var _switch_key_held: bool = false
var _active_ring: MeshInstance3D = null
var _active_arrow: MeshInstance3D = null
var _aim_chev: MeshInstance3D = null
var _aim_dir: Vector2 = Vector2(1.0, 0.0)

var _crowd_mmi: MultiMeshInstance3D = null
var _crowd_base: Array = []  # Array of {pos: Vector3, phase: float, yaw: float}
var _crowd_t: float = 0.0
var _match_t: float = 0.0
var _score_a: int = 0
var _score_b: int = 0
var _time_left: float = MATCH_SECONDS
var _goal_pause: float = 0.0
var _goal_team: int = -1
var _goal_confetti: Array = []
var _match_over: bool = false

# Kontrol sentuh
var _last_move_in: Vector2 = Vector2.ZERO

# HUD
var _canvas: CanvasLayer
var _score_lbl: Label
var _score_a_lbl: Label
var _score_b_lbl: Label
var _timer_lbl: Label
var _round_lbl: Label
var _banner_lbl: Label
var _banner_t: float = 0.0
var _touch_pad: Control
var _cmd_bar: PanelContainer
var _squad_order: String = "auto"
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
	_build_active_markers()
	_setup_camera()
	_build_hud()
	_reset_kickoff()
	_show_banner(("%s — FUTSAL 5v5 KICK OFF!" % String(ROUND_NAMES[cup_round])) if is_tournament else "FUTSAL 5v5 — KICK OFF!")

func _play_sfx(sfx_name: String, vol: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.play_sfx(sfx_name, vol)

func _show_banner(txt: String, dur: float = 2.4) -> void:
	if _banner_lbl != null:
		_banner_lbl.text = txt
		_banner_lbl.visible = true
		_banner_t = dur

func _get_active_player() -> Dictionary:
	if _players.is_empty():
		return {}
	_active_player_idx = clampi(_active_player_idx, 0, _players.size() - 1)
	return _players[_active_player_idx]

func _set_active_player(new_idx: int, announce: bool = true) -> void:
	if new_idx < 0 or new_idx >= _players.size():
		return
	if int(_players[new_idx]["team"]) != 0:
		return
	for i in range(_players.size()):
		_players[i]["is_player"] = (i == new_idx)
	_active_player_idx = new_idx
	var role_key: String = String(_players[new_idx]["role"])
	var role_name: String = String(ROLE_LABELS.get(role_key, role_key.to_upper()))
	if _touch_pad != null:
		_touch_pad.update_button("switch", role_name, Color(0.62, 0.32, 0.96))
	if announce:
		_play_sfx("switch", 0.5)
		pass

func _switch_to_best_teammate() -> void:
	if _players.is_empty():
		return
	if _switch_cycle_t <= 0.0:
		_switch_visited.clear()
	if not _switch_visited.has(_active_player_idx):
		_switch_visited.append(_active_player_idx)
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)
	var candidates: Array = []
	for i in range(_players.size()):
		var p: Dictionary = _players[i]
		if int(p["team"]) != 0 or i == _active_player_idx:
			continue
		var d: float = (p["pos"] as Vector3).distance_to(b_xz)
		if String(p["role"]) == "gk" and _ball_pos.x > -14.0:
			d += 18.0
		candidates.append({"idx": i, "d": d})
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))

	var pick_idx: int = -1
	for c in candidates:
		var cid: int = int(c["idx"])
		if not _switch_visited.has(cid):
			pick_idx = cid
			break
	if pick_idx == -1:
		_switch_visited.clear()
		_switch_visited.append(_active_player_idx)
		pick_idx = int(candidates[0]["idx"])
	_switch_visited.append(pick_idx)
	_switch_cycle_t = 2.8
	_auto_switch_cd = 6.5
	_set_active_player(pick_idx, true)


func _auto_switch_closest_to_ball() -> void:
	if _players.is_empty() or _auto_switch_cd > 0.0:
		return
	var act: Dictionary = _get_active_player()
	if act.is_empty():
		return
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)
	var act_d: float = (act["pos"] as Vector3).distance_to(b_xz)
	if act_d <= 14.0:
		return
	var best_idx: int = _active_player_idx
	var best_d: float = 3.0
	for i in range(_players.size()):
		var p: Dictionary = _players[i]
		if int(p["team"]) != 0 or i == _active_player_idx:
			continue
		if String(p["role"]) == "gk" and _ball_pos.x > -14.0:
			continue
		var d: float = (p["pos"] as Vector3).distance_to(b_xz)
		if d < best_d:
			best_d = d
			best_idx = i
	if best_idx != _active_player_idx:
		_auto_switch_cd = 2.0
		_set_active_player(best_idx, false)


func _spawn_goal_celebration(origin: Vector3) -> void:
	var cols: Array = [
		Color(1.0, 0.84, 0.16), Color(0.20, 0.94, 1.0),
		Color(1.0, 0.32, 0.58), Color(0.24, 0.96, 0.48)
	]
	for _i in range(26):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.22, 0.22, 0.06)
		mi.mesh = bm; mi.position = origin
		var col: Color = cols[randi() % cols.size()]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 1.8
		mi.material_override = mat
		add_child(mi)
		var ang: float = randf() * TAU
		var spd: float = randf_range(3.5, 8.5)
		_goal_confetti.append({
			"node": mi,
			"vel": Vector3(cos(ang) * spd, randf_range(5.0, 10.5), sin(ang) * spd),
			"rv": Vector3(randf_range(-10, 10), randf_range(-10, 10), randf_range(-10, 10)),
			"life": randf_range(1.6, 2.4),
		})

func _build_stadium() -> void:
	var mdef: Dictionary = MapLoader.load_map(map_id)
	var outer_cols: Dictionary = {
		"island": Color(0.14, 0.36, 0.52),
		"canyon": Color(0.32, 0.18, 0.12),
		"factory": Color(0.07, 0.09, 0.14),
		"arctic": Color(0.16, 0.28, 0.42),
	}
	# Atmosfer & pencahayaan khas tiap arena
	var env_d: Dictionary = mdef.get("environment", {})
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = MapLoader.color(env_d.get("sky_top", [0.14, 0.28, 0.55]))
	sky_mat.sky_horizon_color = MapLoader.color(env_d.get("sky_hor", [0.48, 0.68, 0.88]))
	sky_mat.ground_bottom_color = sky_mat.sky_top_color.darkened(0.5)
	var sky := Sky.new(); sky.sky_material = sky_mat
	var env := Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.65
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)

	# Lantai dasar stadion luar sesuai gaya arena
	var outer := MeshInstance3D.new()
	var om := BoxMesh.new()
	om.size = Vector3(HALF_X * 2.0 + 58.0, 0.6, HALF_Z * 2.0 + 52.0)
	outer.mesh = om
	outer.position = Vector3(0, -0.45, 0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = outer_cols.get(map_id, Color(0.10, 0.13, 0.20))
	omat.roughness = 0.86
	outer.material_override = omat
	add_child(outer)

	# Lapangan Street Football bertekstur gambar khusus per arena
	var pitch_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF_X * 2.0 + 2.0, HALF_Z * 2.0 + 2.0)
	pitch_mi.mesh = pm
	pitch_mi.position = Vector3(0, 0.01, 0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = PITCH_TEX.get(map_id, PITCH_TEX["island"])
	pmat.roughness = 0.72 if map_id != "arctic" else 0.28
	pmat.metallic = 0.12 if map_id == "factory" else 0.0
	pitch_mi.material_override = pmat
	add_child(pitch_mi)

	# Garis lapangan sudah menyatu rapi pada tekstur Street Football (pitch_*.png)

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

	# Tribun Penonton 4 Tingkat + Penonton Bersorak + 4 Menara Lampu Sorot Stadion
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
		var seats: int = 34
		for s_i in range(seats):
			if rng.randf() < 0.14:
				continue
			var sx: float = lerpf(-HALF_X - 1.5, HALF_X + 1.5, float(s_i) / float(seats - 1)) + rng.randf_range(-0.25, 0.25)
			_crowd_base.append({"pos": Vector3(sx, y + 1.15, z_n), "phase": rng.randf() * TAU, "yaw": 0.0})
			crowd_col_list.append(crowd_colors[rng.randi() % crowd_colors.size()])

	var canopy := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(HALF_X * 2.0 + 8.0, 0.45, 9.5)
	canopy.mesh = cm
	canopy.position = Vector3(0, 9.4, -(HALF_Z + 7.2))
	canopy.rotation_degrees.x = 12.0
	canopy.material_override = roof_mat
	add_child(canopy)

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
	mat.albedo_texture = BALL_TEX
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.roughness = 0.30
	mi.material_override = mat
	_ball_node.add_child(mi)

func _build_active_markers() -> void:
	# Cincin kuning di kaki + penanda melayang di atas kepala pemain aktif (berpindah saat ganti pemain)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1.0, 0.88, 0.16)
	rm.emission_enabled = true
	rm.emission = Color(1.0, 0.82, 0.12)
	rm.emission_energy_multiplier = 1.6

	_active_ring = MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.95
	rt.outer_radius = 1.22
	_active_ring.mesh = rt
	_active_ring.material_override = rm
	add_child(_active_ring)

	_active_arrow = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.02
	cm.height = 0.78
	cm.radial_segments = 10
	_active_arrow.mesh = cm
	_active_arrow.material_override = rm
	add_child(_active_arrow)

	var am := StandardMaterial3D.new()
	am.albedo_color = Color(0.20, 0.94, 1.0)
	am.emission_enabled = true
	am.emission = Color(0.20, 0.94, 1.0)
	am.emission_energy_multiplier = 1.8
	_aim_chev = MeshInstance3D.new()
	var acm := PrismMesh.new()
	acm.size = Vector3(0.55, 0.72, 0.14)
	_aim_chev.mesh = acm
	_aim_chev.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_aim_chev.material_override = am
	add_child(_aim_chev)

func _spawn_teams() -> void:
	_players.clear()
	var pal_a: Dictionary = TeamColors.palette(player_color_idx)
	var pal_b: Dictionary = TeamColors.palette(enemy_color_idx)
	var specs: Array = [
		{"team": 0, "role": "pivot",   "is_p": true,  "pos": Vector3(-6.5, 0, 0.0),   "phase": 0.4},
		{"team": 0, "role": "flank_l", "is_p": false, "pos": Vector3(-11.5, 0, -9.5), "phase": 1.7},
		{"team": 0, "role": "flank_r", "is_p": false, "pos": Vector3(-11.5, 0, 9.5),  "phase": 3.1},
		{"team": 0, "role": "anchor",  "is_p": false, "pos": Vector3(-19.0, 0, 0.0),  "phase": 4.6},
		{"team": 0, "role": "gk",      "is_p": false, "pos": Vector3(-28.5, 0, 0.0),  "phase": 0.0},

		{"team": 1, "role": "pivot",   "is_p": false, "pos": Vector3(6.5, 0, 0.0),    "phase": 0.9},
		{"team": 1, "role": "flank_l", "is_p": false, "pos": Vector3(11.5, 0, -9.5),  "phase": 2.3},
		{"team": 1, "role": "flank_r", "is_p": false, "pos": Vector3(11.5, 0, 9.5),   "phase": 3.8},
		{"team": 1, "role": "anchor",  "is_p": false, "pos": Vector3(19.0, 0, 0.0),   "phase": 5.2},
		{"team": 1, "role": "gk",      "is_p": false, "pos": Vector3(28.5, 0, 0.0),   "phase": 0.0},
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
		_players.append({
			"node": root,
			"home": sp["pos"],
			"pos": sp["pos"],
			"vel": Vector3.ZERO,
			"yaw": PI * 0.5 if t == 0 else -PI * 0.5,
			"team": t,
			"role": String(sp["role"]),
			"is_player": bool(sp["is_p"]),
			"dash_cd": 0.0,
			"kick_cd": 0.0,
			"touch_cd": 0.0,
			"phase": float(sp["phase"]),
		})
	_active_player_idx = 0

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
	for i in range(_players.size()):
		var p: Dictionary = _players[i]
		p["pos"] = p["home"]
		p["vel"] = Vector3.ZERO
		p["yaw"] = PI * 0.5 if int(p["team"]) == 0 else -PI * 0.5
		p["kick_cd"] = 0.0
		p["touch_cd"] = 0.0
		var nd: Node3D = p["node"]
		nd.position = p["pos"]
		nd.rotation.y = float(p["yaw"])
	_set_active_player(0, false)

func _launch_ball(dir2: Vector2, power: float, loft_y: float = 3.0) -> void:
	var d: Vector2 = dir2.normalized()
	if d.length_squared() < 0.01:
		d = Vector2(1.0, 0.0)
	_ball_vel = Vector3(d.x * power, maxf(_ball_vel.y, loft_y), d.y * power)

func _kick_ball_from(p: Dictionary, power: float, aim_override: Vector2 = Vector2.ZERO) -> void:
	var b2 := Vector2(_ball_pos.x, _ball_pos.z)
	var p2 := Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z)
	if b2.distance_to(p2) < BALL_RADIUS + 2.45:
		var dir2: Vector2 = aim_override
		if dir2.length_squared() < 0.04:
			dir2 = _aim_dir
		if dir2.length_squared() < 0.04:
			dir2 = Vector2(sin(float(p["yaw"])), cos(float(p["yaw"])))
		if dir2.length_squared() < 0.01:
			dir2 = (b2 - p2).normalized()
		dir2 = dir2.normalized()
		# Pisahkan bola sedikit dari kaki agar langsung meluncur bebas
		var min_sep: float = BALL_RADIUS + 0.95
		if b2.distance_to(p2) < min_sep:
			_ball_pos.x = p2.x + dir2.x * min_sep
			_ball_pos.z = p2.y + dir2.y * min_sep
		_launch_ball(dir2, power, 5.6)
		p["touch_cd"] = 0.34
		_play_sfx("build", 0.3)

func _get_team_gk_z(team_id: int) -> float:
	for p in _players:
		if int(p["team"]) == team_id and String(p["role"]) == "gk":
			return (p["pos"] as Vector3).z
	return 0.0

func _find_open_teammate(passer: Dictionary, allow_lateral: bool = false) -> Dictionary:
	var t: int = int(passer["team"])
	var dir_x: float = 1.0 if t == 0 else -1.0
	var p_pos: Vector3 = passer["pos"]
	var best: Dictionary = {}
	var best_score: float = -999.0
	for p in _players:
		if int(p["team"]) != t or p == passer or String(p["role"]) == "gk":
			continue
		var m_pos: Vector3 = p["pos"]
		var advance: float = (m_pos.x - p_pos.x) * dir_x
		if not allow_lateral and advance < 1.5:
			continue
		if allow_lateral and advance < -3.0:
			continue
		var dist: float = p_pos.distance_to(m_pos)
		if dist < 4.0 or dist > 30.0:
			continue
		# Hitung ruang kosong di sekitar rekan dari lawan terdekat
		var nearest_opp: float = 18.0
		for opp in _players:
			if int(opp["team"]) == t:
				continue
			nearest_opp = minf(nearest_opp, (opp["pos"] as Vector3).distance_to(m_pos))
		var score: float = advance * 0.85 + nearest_opp * 1.35 - absf(dist - 14.0) * 0.25
		if bool(p["is_player"]):
			score += 9.0
		if score > best_score:
			best_score = score
			best = p
	return best

func _compute_ai_touch_kick(p: Dictionary) -> void:
	# Saat AI menyentuh bola, AI langsung menendang/mengumpan/sapu bersih (bukan mendorong bola terus-terusan)
	var team: int = int(p["team"])
	var role: String = String(p["role"])
	var atk_dir: float = 1.0 if team == 0 else -1.0
	var enemy_goal_x: float = HALF_X * atk_dir
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)

	if role == "gk":
		var wing_mate: Dictionary = _find_open_teammate(p, true)
		var dir3: Vector3
		if not wing_mate.is_empty():
			var lead: Vector3 = (wing_mate["pos"] as Vector3) + Vector3(atk_dir * 4.5, 0.0, 0.0)
			dir3 = (lead - b_xz).normalized()
		else:
			dir3 = Vector3(atk_dir, 0.0, randf_range(-0.45, 0.45)).normalized()
		_launch_ball(Vector2(dir3.x, dir3.z), 29.5, 5.4)
		_play_sfx("build", -2.0)
		return

	if team == 0 and _squad_order == "pass":
		var active_p: Dictionary = _get_active_player()
		if not active_p.is_empty() and active_p != p:
			var lead_u: Vector3 = (active_p["pos"] as Vector3) + (active_p["vel"] as Vector3) * 0.35
			var d_u: Vector3 = (lead_u - b_xz).normalized()
			_launch_ball(Vector2(d_u.x, d_u.z), 25.5, 2.8)
			_play_sfx("switch", -2.0)
			return

	var dist_to_goal: float = absf(enemy_goal_x - b_xz.x)
	var nearest_opp_d: float = 99.0
	var lane_blocked: bool = false
	var to_goal_dir: Vector3 = (Vector3(enemy_goal_x, 0.0, 0.0) - b_xz).normalized()
	for opp in _players:
		if int(opp["team"]) == team:
			continue
		var op: Vector3 = opp["pos"]
		nearest_opp_d = minf(nearest_opp_d, op.distance_to(b_xz))
		var rel: Vector3 = op - b_xz
		if String(opp["role"]) != "gk" and rel.length() < 9.5 and rel.normalized().dot(to_goal_dir) > 0.86:
			lane_blocked = true

	if dist_to_goal < 26.0 and (not lane_blocked or dist_to_goal < 14.5):
		var opp_gk_z: float = _get_team_gk_z(1 - team)
		var aim_z: float = (-GOAL_HALF_Z + 1.25) if opp_gk_z > 0.2 else (GOAL_HALF_Z - 1.25)
		aim_z += randf_range(-0.55, 0.55)
		var shot_d: Vector3 = (Vector3(enemy_goal_x, 0.0, aim_z) - b_xz).normalized()
		var shot_pwr: float = 29.5 + float(cup_round) * 1.4
		_launch_ball(Vector2(shot_d.x, shot_d.z), shot_pwr, 4.2)
		_play_sfx("build", -1.5)
		return

	var mate: Dictionary = _find_open_teammate(p, lane_blocked or nearest_opp_d < 5.5)
	if not mate.is_empty() and (lane_blocked or nearest_opp_d < 6.0 or randf() < 0.72):
		var lead_m: Vector3 = (mate["pos"] as Vector3) + (mate["vel"] as Vector3) * 0.38 + Vector3(atk_dir * 3.0, 0.0, 0.0)
		var pass_d: Vector3 = (lead_m - b_xz).normalized()
		var pass_pwr: float = clampf(b_xz.distance_to(lead_m) * 1.28, 17.5, 26.5)
		_launch_ball(Vector2(pass_d.x, pass_d.z), pass_pwr, 2.2)
		_play_sfx("switch", -3.0)
		return

	# Jika ditekan di area sendiri, sapu jauh ke ruang kosong; jika bebas, dribble terkontrol ke depan
	var in_own_def: bool = (b_xz.x - (-HALF_X * atk_dir)) * atk_dir < 15.0
	var side_bias: float = -0.32 if _ball_pos.z > 2.5 else (0.32 if _ball_pos.z < -2.5 else randf_range(-0.28, 0.28))
	var drive_d := Vector3(atk_dir, 0.0, side_bias).normalized()
	var drive_pwr: float = 25.0 if (in_own_def and nearest_opp_d < 6.0) else 15.0
	_launch_ball(Vector2(drive_d.x, drive_d.z), drive_pwr, 2.2 if drive_pwr > 20.0 else 0.8)
	_play_sfx("switch", -3.5)

func _pick_team_pressers(team_id: int, pred_ball: Vector3) -> Array:
	# Kembalikan [primary_chaser, secondary_support] dari AI outfield terdekat ke posisi prediksi bola
	var list: Array = []
	var user_close: bool = false
	if team_id == 0:
		var up: Dictionary = _get_active_player()
		if not up.is_empty() and (up["pos"] as Vector3).distance_to(pred_ball) < 5.2:
			user_close = true
	for p in _players:
		if int(p["team"]) != team_id or bool(p["is_player"]) or String(p["role"]) == "gk":
			continue
		list.append({"p": p, "d": (p["pos"] as Vector3).distance_squared_to(pred_ball)})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	var primary: Dictionary = {} if (user_close or list.is_empty()) else list[0]["p"]
	var secondary: Dictionary = {}
	if user_close and not list.is_empty():
		secondary = list[0]["p"]
	elif list.size() >= 2:
		secondary = list[1]["p"]
	return [primary, secondary]

func _team_has_initiative(team_id: int, b_xz: Vector3) -> bool:
	var min_own: float = INF
	var min_opp: float = INF
	for p in _players:
		var d: float = (p["pos"] as Vector3).distance_squared_to(b_xz)
		if int(p["team"]) == team_id:
			min_own = minf(min_own, d)
		else:
			min_opp = minf(min_opp, d)
	return min_own <= min_opp

func _find_dangerous_opponent(team_id: int, b_xz: Vector3, exclude_closest: bool = true) -> Dictionary:
	var own_goal_x: float = -HALF_X if team_id == 0 else HALF_X
	var best: Dictionary = {}
	var best_score: float = -999.0
	var closest_opp: Dictionary = {}
	var closest_d: float = INF
	for p in _players:
		if int(p["team"]) == team_id or String(p["role"]) == "gk":
			continue
		var d: float = (p["pos"] as Vector3).distance_squared_to(b_xz)
		if d < closest_d:
			closest_d = d
			closest_opp = p
	for p in _players:
		if int(p["team"]) == team_id or String(p["role"]) == "gk":
			continue
		if exclude_closest and p == closest_opp:
			continue
		var pos: Vector3 = p["pos"]
		var threat: float = -absf(pos.x - own_goal_x) - pos.distance_to(b_xz) * 0.35
		if threat > best_score:
			best_score = threat
			best = p
	return best

func _process(delta: float) -> void:
	_crowd_t += delta
	_match_t += delta
	if _switch_cycle_t > 0.0:
		_switch_cycle_t = maxf(0.0, _switch_cycle_t - delta)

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
	# Update partikel selebrasi gol
	if not _goal_confetti.is_empty():
		var keep_c: Array = []
		for cf in _goal_confetti:
			var nd: Node3D = cf["node"]
			var vel: Vector3 = cf["vel"]
			vel.y -= 9.5 * delta
			cf["vel"] = vel
			nd.position += vel * delta
			nd.rotation += (cf["rv"] as Vector3) * delta
			cf["life"] = float(cf["life"]) - delta
			if float(cf["life"]) <= 0.0:
				nd.queue_free()
			else:
				keep_c.append(cf)
		_goal_confetti = keep_c

	if _goal_pause > 0.0:
		_goal_pause -= delta
		for p in _players:
			var nd: Node3D = p["node"]
			if int(p["team"]) == _goal_team:
				var jp: float = absf(sin(_match_t * 9.5 + float(p["phase"]))) * 1.15
				nd.position.y = jp
				nd.rotation.y += 5.5 * delta
				nd.rotation.z = sin(_match_t * 9.5 + float(p["phase"])) * 0.16
			else:
				nd.position.y = 0.0
				nd.rotation.z = 0.0
		# Biarkan bola terus masuk hingga menyentuh jaring belakang gawang
		_ball_pos += _ball_vel * delta
		_ball_vel *= pow(0.18, delta)
		var net_x: float = HALF_X + 2.65
		if absf(_ball_pos.x) > net_x:
			_ball_pos.x = signf(_ball_pos.x) * net_x
			_ball_vel.x = -_ball_vel.x * 0.22
		_ball_pos.z = clampf(_ball_pos.z, -(GOAL_HALF_Z - 0.55), GOAL_HALF_Z - 0.55)
		_ball_pos.y = maxf(BALL_RADIUS, _ball_pos.y - BALL_GRAVITY * delta * 0.35)
		_ball_node.position = _ball_pos
		_ball_node.rotation.x += _ball_vel.z * delta * 0.48
		_ball_node.rotation.z -= _ball_vel.x * delta * 0.48
		var cam_tgt := Vector3(_ball_pos.x * 0.72, 11.5, _ball_pos.z * 0.45 + 15.5)
		_cam.position = _cam.position.lerp(cam_tgt, minf(1.0, 5.0 * delta))
		_cam.look_at(Vector3(_ball_pos.x * 0.9, 1.2, _ball_pos.z * 0.7), Vector3.UP)
		if _goal_pause <= 0.0:
			for p in _players:
				var nd2: Node3D = p["node"]
				nd2.position.y = 0.0
				nd2.rotation.z = 0.0
			_goal_team = -1
			_reset_kickoff()
		return

	_time_left = maxf(0.0, _time_left - delta)
	if _time_left <= 0.0:
		_finish_match()
		return

	# Input Gerak User (Joystick + Keyboard)
	var move_in: Vector2 = _touch_pad.joystick_vector if _touch_pad != null else Vector2.ZERO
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
	_last_move_in = move_in
	if move_in.length() > 0.12:
		_aim_dir = move_in.normalized()
	elif _cam != null and get_viewport() != null:
		var act_p: Dictionary = _get_active_player()
		if not act_p.is_empty():
			var mpos: Vector2 = get_viewport().get_mouse_position()
			var ro: Vector3 = _cam.project_ray_origin(mpos)
			var rd: Vector3 = _cam.project_ray_normal(mpos)
			if absf(rd.y) > 0.001:
				var t_hit: float = -ro.y / rd.y
				if t_hit > 0.0:
					var hit_p: Vector3 = ro + rd * t_hit
					var ap: Vector3 = act_p["pos"]
					var cv := Vector2(hit_p.x - ap.x, hit_p.z - ap.z)
					if cv.length_squared() > 0.25:
						_aim_dir = cv.normalized()

	_auto_switch_cd = maxf(0.0, _auto_switch_cd - delta)
	_auto_switch_closest_to_ball()

	# Keyboard Ganti Pemain (TAB atau Q)
	var sw_down: bool = Input.is_key_pressed(KEY_TAB) or Input.is_key_pressed(KEY_Q)
	if sw_down and not _switch_key_held:
		_switch_to_best_teammate()
	_switch_key_held = sw_down

	var ally_spd: float = 10.6
	var enemy_spd: float = (8.4 if difficulty == "easy" else (11.1 if difficulty == "hard" else 9.8)) + float(cup_round - 1) * 0.45
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)
	var b_vel_xz := Vector3(_ball_vel.x, 0.0, _ball_vel.z)
	var pred_ball := Vector3(
		clampf(b_xz.x + b_vel_xz.x * 0.34, -HALF_X + 1.5, HALF_X - 1.5),
		0.0,
		clampf(b_xz.z + b_vel_xz.z * 0.34, -HALF_Z + 1.5, HALF_Z - 1.5)
	)

	var press_a: Array = _pick_team_pressers(0, pred_ball)
	var press_b: Array = _pick_team_pressers(1, pred_ball)
	var init_a: bool = _team_has_initiative(0, b_xz)
	var init_b: bool = not init_a

	for p in _players:
		p["dash_cd"] = maxf(0.0, float(p["dash_cd"]) - delta)
		p["kick_cd"] = maxf(0.0, float(p["kick_cd"]) - delta)
		p["touch_cd"] = maxf(0.0, float(p["touch_cd"]) - delta)
		var pos: Vector3 = p["pos"]
		var cur_vel: Vector3 = p["vel"]
		var desired_vel := Vector3.ZERO
		var team: int = int(p["team"])
		var atk_dir: float = 1.0 if team == 0 else -1.0
		var enemy_goal_x: float = HALF_X * atk_dir
		var own_goal_x: float = -HALF_X * atk_dir

		if bool(p["is_player"]):
			desired_vel = Vector3(move_in.x, 0.0, move_in.y) * 11.6
			if Input.is_key_pressed(KEY_SPACE) and float(p["kick_cd"]) <= 0.0:
				p["kick_cd"] = 0.42
				_kick_ball_from(p, 33.5, _aim_dir)
		else:
			var role: String = String(p["role"])
			var spd: float = ally_spd if team == 0 else enemy_spd
			var primary: Dictionary = press_a[0] if team == 0 else press_b[0]
			var secondary: Dictionary = press_a[1] if team == 0 else press_b[1]
			var has_init: bool = init_a if team == 0 else init_b
			var is_primary: bool = (p == primary)
			var is_secondary: bool = (p == secondary)
			var phase: float = float(p["phase"])
			var weave_z: float = sin(_match_t * 1.85 + phase) * 3.4
			var weave_x: float = cos(_match_t * 1.45 + phase * 1.3) * 2.6
			var target: Vector3 = pos

			if role == "gk":
				# Kiper melacak sudut bola di busur gawang, maju cepat jika bola melambat di kotak penalti
				var in_box: bool = absf(pred_ball.x - own_goal_x) < 11.5 and absf(pred_ball.z) < 10.2
				if in_box and (b_vel_xz.length() < 16.0 or pos.distance_to(b_xz) < 6.5):
					target = pred_ball
				else:
					var goal_line_x: float = own_goal_x + atk_dir * (3.0 + clampf((18.0 - absf(b_xz.x - own_goal_x)) * 0.14, 0.0, 2.2))
					var track_z: float = clampf(pred_ball.z * 0.72, -GOAL_HALF_Z + 0.9, GOAL_HALF_Z - 0.9)
					target = Vector3(goal_line_x, 0.0, track_z)
			elif is_primary:
				# Intercept bola dengan sudut serangan (bukan mengejar posisi lama)
				var to_goal := Vector3(enemy_goal_x, 0.0, clampf(pred_ball.z * 0.30, -3.5, 3.5)) - pred_ball
				var dir_g: Vector3 = to_goal.normalized()
				var dist_p: float = pos.distance_to(pred_ball)
				var behind_ok: bool = ((pred_ball.x - pos.x) * atk_dir) > -0.6
				if behind_ok or dist_p < 3.6:
					target = pred_ball
				else:
					# Putar sedikit ke belakang bola agar tendangan mengarah ke gawang lawan
					var flank_sign: float = 1.0 if (pos.z >= pred_ball.z) else -1.0
					target = pred_ball - dir_g * 2.2 + Vector3(0.0, 0.0, flank_sign * 1.6)
				spd *= 1.06
			else:
				var tac_bias: float = 0.0
				if team == 0:
					if _squad_order == "attack":
						tac_bias = 9.5
					elif _squad_order == "defend":
						tac_bias = -11.5

				if is_secondary and not has_init:
					# Tekanan sekunder / jaga lawan berbahaya & potong jalur umpan
					var opp: Dictionary = _find_dangerous_opponent(team, b_xz, true)
					if not opp.is_empty():
						var opp_p: Vector3 = opp["pos"]
						var goal_pt := Vector3(own_goal_x, 0.0, 0.0)
						target = opp_p.lerp(goal_pt, 0.28).lerp(pred_ball, 0.22)
					else:
						target = pred_ball.lerp(Vector3(own_goal_x, 0.0, 0.0), 0.35)
				else:
					# Pergerakan taktis dinamis: buka ruang, menusuk ke tiang jauh, & berotasi mengikuti bola
					var atk_push: float = (8.5 if has_init else -4.0) + tac_bias
					if role == "flank_l":
						# Jika bola di sisi kanan (+Z), sayap kiri menusuk ke dalam (far-post run); jika di kiri, melebar
						var base_z: float = -5.8 if b_xz.z > 3.5 else -12.2
						target = Vector3(
							clampf(pred_ball.x + atk_dir * (atk_push + 1.5) + weave_x, -HALF_X + 5.5, HALF_X - 3.5),
							0.0,
							clampf(base_z + weave_z * 0.75, -HALF_Z + 2.2, -2.0)
						)
					elif role == "flank_r":
						var base_z_r: float = 5.8 if b_xz.z < -3.5 else 12.2
						target = Vector3(
							clampf(pred_ball.x + atk_dir * (atk_push + 1.5) + weave_x, -HALF_X + 5.5, HALF_X - 3.5),
							0.0,
							clampf(base_z_r + weave_z * 0.75, 2.0, HALF_Z - 2.2)
						)
					elif role == "anchor":
						# Bek jangkar menutup koridor tengah antara bola & gawang sendiri, maju bantu saat menyerang
						var mid_x: float = lerpf(own_goal_x + atk_dir * 8.5, pred_ball.x - atk_dir * 6.5, 0.62 if has_init else 0.42)
						target = Vector3(
							clampf(mid_x + tac_bias * 0.55 + weave_x * 0.4, -HALF_X + 6.0, HALF_X - 7.5),
							0.0,
							clampf(pred_ball.z * 0.52 + weave_z * 0.45, -8.5, 8.5)
						)
					else:
						# Pivot mencari kantong ruang di belakang garis pertahanan lawan
						var pocket_z: float = clampf(-pred_ball.z * 0.45 + weave_z, -9.5, 9.5)
						target = Vector3(
							clampf(pred_ball.x + atk_dir * (atk_push + 3.5) + weave_x, -HALF_X + 6.0, HALF_X - 3.2),
							0.0,
							pocket_z
						)

			var to_t: Vector3 = target - pos
			to_t.y = 0.0
			var dist_t: float = to_t.length()
			if dist_t > 0.45:
				var ramp: float = clampf(dist_t / 2.2, 0.35, 1.0)
				desired_vel = to_t.normalized() * spd * ramp

		# Akselerasi halus agar gerakan atletis & responsif
		var accel: float = 16.0 if bool(p["is_player"]) else 10.5
		cur_vel = cur_vel.lerp(desired_vel, minf(1.0, accel * delta))
		pos += cur_vel * delta
		pos.x = clampf(pos.x, -HALF_X + 1.0, HALF_X - 1.0)
		pos.z = clampf(pos.z, -HALF_Z + 1.0, HALF_Z - 1.0)
		if cur_vel.length_squared() > 0.12:
			var target_yaw: float = atan2(cur_vel.x, cur_vel.z)
			p["yaw"] = lerp_angle(float(p["yaw"]), target_yaw, minf(1.0, 14.0 * delta))
		p["vel"] = cur_vel
		p["pos"] = pos

	# Anti-tumpuk antar pemain
	for i in range(_players.size()):
		for j in range(i + 1, _players.size()):
			var pa: Vector3 = _players[i]["pos"]
			var pb: Vector3 = _players[j]["pos"]
			var d2 := Vector2(pb.x - pa.x, pb.z - pa.z)
			var dist: float = d2.length()
			if dist > 0.01 and dist < 1.90:
				var push := d2 / dist * (1.90 - dist) * 0.5
				pa.x -= push.x
				pa.z -= push.y
				pb.x += push.x
				pb.z += push.y
				_players[i]["pos"] = pa
				_players[j]["pos"] = pb

	# Sinkronkan visual pemain & TENDANG-SENTUH bola (tanpa menyeret / mendorong lengket!)
	for p in _players:
		var pos: Vector3 = p["pos"]
		var nd: Node3D = p["node"]
		nd.position = pos
		nd.rotation.y = float(p["yaw"])

		var diff_b := Vector2(_ball_pos.x - pos.x, _ball_pos.z - pos.z)
		var d_b: float = diff_b.length()
		var min_d: float = BALL_RADIUS + 0.78
		if d_b > 0.001 and d_b < min_d:
			var n2: Vector2 = diff_b / d_b
			if float(p["touch_cd"]) <= 0.0:
				p["touch_cd"] = 0.28 if bool(p["is_player"]) else 0.34
				if bool(p["is_player"]):
					# User menendang sesuai arah cursor / bidikan aktif!
					var kick_dir: Vector2 = _aim_dir if _aim_dir.length_squared() > 0.01 else Vector2(sin(float(p["yaw"])), cos(float(p["yaw"])))
					if kick_dir.length_squared() < 0.01:
						kick_dir = n2
					var p_spd: float = (p["vel"] as Vector3).length()
					var kick_pwr: float = 22.0 + clampf(p_spd * 0.45, 0.0, 5.5)
					_ball_pos.x = pos.x + kick_dir.x * (min_d + 0.24)
					_ball_pos.z = pos.z + kick_dir.y * (min_d + 0.24)
					_launch_ball(kick_dir, kick_pwr, 2.8)
					_play_sfx("switch", -3.0)
				else:
					_ball_pos.x = pos.x + n2.x * (min_d + 0.24)
					_ball_pos.z = pos.z + n2.y * (min_d + 0.24)
					_compute_ai_touch_kick(p)
			else:
				# Selama cooldown sentuh, pisahkan posisi saja tanpa menyeret/mengubah kecepatan bola
				_ball_pos.x = pos.x + n2.x * min_d
				_ball_pos.z = pos.z + n2.y * min_d

	# Fisika bola 3D: gerak bebas, gravitasi/pantulan lantai ringan, gesekan rendah, pantulan dinding, & deteksi GOL
	var on_ground: bool = (_ball_pos.y <= BALL_RADIUS + 0.04 and _ball_vel.y <= 0.05)
	if not on_ground or _ball_vel.y > 0.0:
		_ball_vel.y -= BALL_GRAVITY * delta
	_ball_pos += _ball_vel * delta
	if _ball_pos.y <= BALL_RADIUS:
		_ball_pos.y = BALL_RADIUS
		if _ball_vel.y < -2.2:
			_ball_vel.y = -_ball_vel.y * 0.46
		else:
			_ball_vel.y = 0.0

	var drag: float = pow(0.56, delta) if _ball_pos.y <= BALL_RADIUS + 0.08 else pow(0.84, delta)
	_ball_vel.x *= drag
	_ball_vel.z *= drag

	if absf(_ball_pos.z) > HALF_Z - BALL_RADIUS:
		_ball_pos.z = signf(_ball_pos.z) * (HALF_Z - BALL_RADIUS)
		_ball_vel.z = -_ball_vel.z * 0.86
		_play_sfx("drop", -5.0)
	if absf(_ball_pos.x) > HALF_X - BALL_RADIUS:
		if absf(_ball_pos.z) < GOAL_HALF_Z - BALL_RADIUS * 0.25:
			# Gol hanya sah setelah SELURUH bola melewati garis gawang!
			if absf(_ball_pos.x) > HALF_X + BALL_RADIUS * 0.55:
				if _ball_pos.x > 0.0:
					_score_a += 1
					_goal_team = 0
					_show_banner("GOOOAL!! TIM KAMU MENCETAK GOL! (%d - %d)" % [_score_a, _score_b], 2.4)
					_play_sfx("victory", 0.6)
				else:
					_score_b += 1
					_goal_team = 1
					_show_banner("LAWAN MENCETAK GOL! (%d - %d)" % [_score_a, _score_b], 2.2)
					_play_sfx("explosion", 0.3)
				_spawn_goal_celebration(Vector3((HALF_X + 1.4) * (1.0 if _goal_team == 0 else -1.0), 1.6, _ball_pos.z))
				_goal_pause = 2.35
		else:
			_ball_pos.x = signf(_ball_pos.x) * (HALF_X - BALL_RADIUS)
			_ball_vel.x = -_ball_vel.x * 0.86
			_play_sfx("drop", -5.0)

	_ball_node.position = _ball_pos
	_ball_node.rotation.x += _ball_vel.z * delta * 0.48
	_ball_node.rotation.z -= _ball_vel.x * delta * 0.48

	# Update penanda pemain aktif & kamera mengikuti pemain aktif + bola
	var active_p: Dictionary = _get_active_player()
	var active_pos: Vector3 = active_p["pos"] if not active_p.is_empty() else Vector3.ZERO
	if _active_ring != null:
		_active_ring.position = Vector3(active_pos.x, 0.12, active_pos.z)
	if _active_arrow != null:
		_active_arrow.position = Vector3(active_pos.x, 3.25 + sin(_match_t * 6.0) * 0.22, active_pos.z)
		_active_arrow.rotation.y += delta * 2.8
	if _aim_chev != null and _aim_dir.length_squared() > 0.01:
		_aim_chev.position = Vector3(active_pos.x + _aim_dir.x * 1.45, 0.14, active_pos.z + _aim_dir.y * 1.45)
		_aim_chev.rotation.y = atan2(_aim_dir.x, _aim_dir.y)

	# Kamera stadion siaran TV: melacak BOLA saja secara halus (tidak ikut melompat saat auto-switch pemain!)
	var target_focus := Vector3(
		clampf(_ball_pos.x, -HALF_X * 0.85, HALF_X * 0.85),
		0.0,
		clampf(_ball_pos.z, -HALF_Z * 0.75, HALF_Z * 0.75)
	)
	_cam_focus = _cam_focus.lerp(target_focus, minf(1.0, 3.2 * delta))
	_cam.position = _cam.position.lerp(Vector3(_cam_focus.x * 0.60, 27.5, _cam_focus.z * 0.38 + 28.5), minf(1.0, 3.6 * delta))
	_cam.look_at(Vector3(_cam_focus.x * 0.72, 0.8, _cam_focus.z * 0.48), Vector3.UP)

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
	_end_sub.text += "\n" + MatchStatsScript.report(self, _score_a > _score_b, _score_a, {"score_a": _score_a, "score_b": _score_b, "round": cup_round, "tournament": is_tournament})
	if won:
		_end_overlay.anchor_top = 0.58
		VictoryShowcase.launch(self, Color(0.14, 0.56, 1.0), Color(1.0, 0.84, 0.18), 4)
	_end_overlay.visible = true

func _update_hud() -> void:
	if _score_a_lbl != null:
		_score_a_lbl.text = "%02d" % _score_a
	if _score_b_lbl != null:
		_score_b_lbl.text = "%02d" % _score_b
	var mins: int = int(_time_left) / 60
	var secs: int = int(_time_left) % 60
	_timer_lbl.text = "%02d:%02d" % [mins, secs]
	_round_lbl.text = String(ROUND_NAMES[cup_round]) if is_tournament else "STREET 5v5"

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

	# Papan Skor Digital LED di Tengah Atas
	var board := PanelContainer.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	board.offset_left = -230
	board.offset_right = 230
	board.offset_top = 10
	board.offset_bottom = 68
	var b_style := _make_box(Color(0.04, 0.06, 0.12, 0.94), 16, Color(0.20, 0.88, 1.0), 2)
	b_style.content_margin_left = 14
	b_style.content_margin_right = 14
	b_style.content_margin_top = 4
	b_style.content_margin_bottom = 4
	board.add_theme_stylebox_override("panel", b_style)
	root.add_child(board)

	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 12)
	board.add_child(bh)

	var tag_a := _hud_lbl("KAMU", 13, Color(0.38, 0.78, 1.0))
	var box_a := PanelContainer.new()
	var sba := _make_box(Color(0.08, 0.24, 0.56), 10, Color(0.30, 0.75, 1.0), 2)
	sba.content_margin_left = 10; sba.content_margin_right = 10
	box_a.add_theme_stylebox_override("panel", sba)
	_score_a_lbl = _hud_lbl("00", 26, Color(1.0, 0.96, 0.70))
	box_a.add_child(_score_a_lbl)

	var mid_v := VBoxContainer.new()
	mid_v.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_v.add_theme_constant_override("separation", 0)
	_timer_lbl = _hud_lbl("02:00", 20, Color(0.96, 0.98, 1.0))
	_round_lbl = _hud_lbl("STREET 5v5", 10, Color(0.24, 0.94, 1.0))
	mid_v.add_child(_timer_lbl)
	mid_v.add_child(_round_lbl)

	var box_b := PanelContainer.new()
	var sbb := _make_box(Color(0.52, 0.10, 0.14), 10, Color(1.0, 0.36, 0.34), 2)
	sbb.content_margin_left = 10; sbb.content_margin_right = 10
	box_b.add_theme_stylebox_override("panel", sbb)
	_score_b_lbl = _hud_lbl("00", 26, Color(1.0, 0.96, 0.70))
	box_b.add_child(_score_b_lbl)
	var tag_b := _hud_lbl("LAWAN", 13, Color(1.0, 0.45, 0.42))

	for w in [tag_a, box_a, mid_v, box_b, tag_b]:
		bh.add_child(w)

	var exit_btn := Button.new()
	exit_btn.text = "◀ Lobi"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_btn.offset_left = -126
	exit_btn.offset_right = -16
	exit_btn.offset_top = 12
	exit_btn.offset_bottom = 58
	exit_btn.add_theme_font_size_override("font_size", 17)
	exit_btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.30, 0.44, 0.92), 16))
	exit_btn.pressed.connect(func(): exit_requested.emit())
	root.add_child(exit_btn)

	_banner_lbl = _hud_lbl("", 28, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -320
	_banner_lbl.offset_right = 320
	_banner_lbl.offset_top = 80
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	# Kontrol Sentuh Multi-Touch seragam gaya Deathmatch + tombol GANTI pemain
	_touch_pad = UnifiedTouchPad.new()
	root.add_child(_touch_pad)
	_touch_pad.setup_buttons([
		{"id": "kick",   "icon": "kick",   "label": "TENDANG", "col": Color(0.14, 0.82, 0.44), "r": 58.0, "off": Vector2(-112.0, -116.0)},
		{"id": "dash",   "icon": "dash",   "label": "DASH",    "col": Color(0.16, 0.72, 0.96), "r": 44.0, "off": Vector2(-240.0, -102.0)},
		{"id": "switch", "icon": "switch", "label": "PIVOT",   "col": Color(0.62, 0.32, 0.96), "r": 46.0, "off": Vector2(-124.0, -242.0)},
		{"id": "order",  "icon": "order",  "label": "AUTO",    "col": Color(0.10, 0.68, 0.56), "r": 42.0, "off": Vector2(-354.0, -102.0)},
	], true)
	_cmd_bar = QuickCommandBar.new()
	_cmd_bar.anchor_left = 1.0
	_cmd_bar.anchor_right = 1.0
	_cmd_bar.anchor_top = 1.0
	_cmd_bar.anchor_bottom = 1.0
	_cmd_bar.offset_left = -460
	_cmd_bar.offset_right = -24
	_cmd_bar.offset_top = -372
	_cmd_bar.offset_bottom = -308
	root.add_child(_cmd_bar)
	_cmd_bar.setup([
		{"id": "auto",   "label": "AUTO",     "col": Color(0.10, 0.68, 0.56)},
		{"id": "attack", "label": "SERANG",   "col": Color(0.96, 0.40, 0.14)},
		{"id": "defend", "label": "BERTAHAN", "col": Color(0.20, 0.50, 0.94)},
		{"id": "pass",   "label": "OPER!",    "col": Color(0.96, 0.74, 0.14)},
	], "auto")
	_cmd_bar.command_selected.connect(func(cid: String, lbl: String, col: Color):
		_squad_order = cid
		_touch_pad.update_button("order", lbl, col)
		_play_sfx("switch", 0.5)
	)
	_touch_pad.button_pressed.connect(func(btn_id: String):
		if btn_id == "order":
			_cmd_bar.cycle_next()
			return
		if btn_id == "switch":
			_switch_to_best_teammate()
			return
		var p: Dictionary = _get_active_player()
		if p.is_empty():
			return
		if btn_id == "kick" and float(p["kick_cd"]) <= 0.0:
			p["kick_cd"] = 0.42
			_kick_ball_from(p, 33.5, _aim_dir)
		elif btn_id == "dash" and float(p["dash_cd"]) <= 0.0:
			var dash_dir := Vector3(_last_move_in.x, 0.0, _last_move_in.y)
			if dash_dir.length_squared() < 0.04:
				dash_dir = Vector3(sin(float(p["yaw"])), 0.0, cos(float(p["yaw"])))
			dash_dir = dash_dir.normalized()
			p["pos"] = (p["pos"] as Vector3) + dash_dir * 4.8
			p["vel"] = dash_dir * 13.0
			p["dash_cd"] = 1.5
			_play_sfx("switch", 0.5)
	)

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
		var main_n: Node = get_tree().current_scene
		if main_n != null and main_n.has_method("begin_next_round"):
			main_n.begin_next_round()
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
