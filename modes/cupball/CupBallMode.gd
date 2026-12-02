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
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")
const BallCatalog = preload("res://modes/cupball/BallCatalog.gd")

const MatchStatsScript = preload("res://scripts/MatchStats.gd")
signal exit_requested
signal restart_requested

const HALF_X: float = 32.0
const HALF_Z: float = 19.5
const GOAL_HALF_Z: float = 5.6
const BALL_RADIUS: float = 0.78
const BALL_GRAVITY: float = 28.0
const HALF_SECONDS: float = 150.0   # 2 menit 30 detik per babak (2 babak = 5 menit total!)
const MATCH_SECONDS: float = HALF_SECONDS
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
var _ball_carrier: int = -1       # indeks pemain yang sedang menguasai/dribble bola (-1 = bola bebas)
var _switch_btn_through: bool = false
var _shoot_charging: bool = false
var _shoot_charge: float = 0.0
var _pass_btn_attack: bool = true   # tombol OPER/REBUT: true = mode oper
var _steal_cd: float = 0.0        # cooldown global singkat setelah perebutan bola agar tidak ping-pong
var _last_pass_target: int = -1   # target rekan saat mengoper agar auto-switch responsif
var _last_pass_t: float = 0.0
var _players: Array = []          # {node, home, pos, vel, yaw, team, role, is_player, dash_cd, dash_t, dash_dir, evade_t, kick_cd, touch_cd, ai_dec_t, lean, phase}
var _active_player_idx: int = 0
var _switch_visited: Array = []
var _switch_cycle_t: float = 0.0
var _auto_switch_cd: float = 0.0
var _cam_focus: Vector3 = Vector3.ZERO
var _switch_key_held: bool = false
var _space_held: bool = false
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
var _half: int = 1
var _halftime_pause: float = 0.0
var _time_left: float = HALF_SECONDS
var _goal_pause: float = 0.0
var _goal_team: int = -1
var _goal_confetti: Array = []
const CELE_KIND: Dictionary = {"celeb_classic": 0, "celeb_weldstorm": 1, "celeb_cyberneon": 2, "celeb_royal": 3, "celeb_lightning": 4}
var _cele_kind: int = 0          # varian selebrasi gol: 0 konfeti, 1 kembang api, 2 cincin kejut, 3 hujan bintang, 4 badai petir
var _ball_skin: String = "ball_classic"
var _selected_celeb: String = ""
var _cele_mats: Dictionary = {}   # material berbagi per warna (hemat: bukan 1 material per kepingan)
var _cele_box: BoxMesh = null
var _cele_ring: TorusMesh = null
var _goal_mat_l: StandardMaterial3D = null
var _goal_mat_r: StandardMaterial3D = null
var _match_over: bool = false

# Papan LED Digital Perimeter Stadion (10 panel keliling: 6 Utara + 2 Barat + 2 Timur)
const LED_ROTATE_SEC: float = 7.5
var _led_panels: Array = []
var _led_rot_offset: int = 0
var _led_rot_timer: float = 0.0
var _led_flash_t: float = 0.0

# Kontrol sentuh
var _last_move_in: Vector2 = Vector2.ZERO

# HUD
var _canvas: CanvasLayer
var _score_hud: HexScoreboardHud = null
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
	_ball_skin = String(opts.get("ball_skin", "ball_classic"))
	if not BallCatalog.BALLS.has(_ball_skin) or not BallCatalog.is_unlocked("ball", _ball_skin):
		_ball_skin = "ball_classic"
	_selected_celeb = String(opts.get("celeb_id", ""))
	if _selected_celeb != "" and (not BallCatalog.CELEBS.has(_selected_celeb) or not BallCatalog.is_unlocked("celeb", _selected_celeb)):
		_selected_celeb = ""
	_sfx_owner = cfg.get("sfx_owner", null)

	_half = 1
	_halftime_pause = 0.0
	_time_left = HALF_SECONDS
	_build_stadium()
	_build_ball()
	_spawn_teams()
	_build_active_markers()
	_setup_camera()
	_build_hud()
	_reset_kickoff()
	_show_banner(("%s · BABAK 1 — KICK OFF!" % String(ROUND_NAMES[cup_round])) if is_tournament else "FUTSAL 5v5 · BABAK 1 — KICK OFF!")

func _team_atk_dir(team_id: int) -> float:
	# Babak 1: tim 0 (KAMU) serang ke kanan (+1), tim 1 (LAWAN) ke kiri (-1)
	# Babak 2: TUKAR SISI & POSISI KIPER! tim 0 serang ke kiri (-1), tim 1 ke kanan (+1)
	var base: float = 1.0 if team_id == 0 else -1.0
	return base if _half == 1 else -base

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

func _pred_ball_xz(lookahead: float = 0.25) -> Vector3:
	return Vector3(
		clampf(_ball_pos.x + _ball_vel.x * lookahead, -HALF_X + 1.5, HALF_X - 1.5),
		0.0,
		clampf(_ball_pos.z + _ball_vel.z * lookahead, -HALF_Z + 1.5, HALF_Z - 1.5)
	)

func _switch_to_best_teammate() -> void:
	if _players.is_empty():
		return
	var pred_b: Vector3 = _pred_ball_xz(0.25)
	var own_gx0: float = -HALF_X * _team_atk_dir(0)
	var candidates: Array = []
	for i in range(_players.size()):
		var p: Dictionary = _players[i]
		if int(p["team"]) != 0:
			continue
		if String(p["role"]) == "gk" and absf(_ball_pos.x - own_gx0) > 15.0:
			continue
		var d: float = (p["pos"] as Vector3).distance_to(pred_b)
		candidates.append({"idx": i, "d": d})
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))

	var pick_idx: int = int(candidates[0]["idx"])
	# Bila pemain aktif saat ini SUDAH paling dekat bola, pindah ke pemain terdekat ke-2 agar tombol tetap berguna
	if pick_idx == _active_player_idx and candidates.size() >= 2:
		pick_idx = int(candidates[1]["idx"])
	if pick_idx == _active_player_idx:
		return
	_auto_switch_cd = 1.6
	_set_active_player(pick_idx, true)


func _auto_switch_closest_to_ball() -> void:
	if _players.is_empty():
		return
	# 1. Jika rekan satu tim (non-GK) baru saja menguasai/menerima bola, langsung serahkan kontrol ke user!
	if _ball_carrier >= 0 and _ball_carrier < _players.size():
		var c: Dictionary = _players[_ball_carrier]
		if int(c["team"]) == 0:
			if _ball_carrier != _active_player_idx and String(c["role"]) != "gk":
				_auto_switch_cd = 0.45
				_set_active_player(_ball_carrier, false)
			return

	# 2. Jika user baru saja mengoper ke target rekan, begitu bola mendekat langsung pindah ke penerima
	if _last_pass_target >= 0 and _last_pass_target < _players.size() and _last_pass_t > 0.0:
		if _last_pass_target != _active_player_idx:
			var tp: Vector3 = _players[_last_pass_target]["pos"]
			if tp.distance_to(Vector3(_ball_pos.x, 0.0, _ball_pos.z)) < 5.5:
				var tgt_idx: int = _last_pass_target
				_last_pass_target = -1
				_last_pass_t = 0.0
				_auto_switch_cd = 0.55
				_set_active_player(tgt_idx, false)
				return

	if _auto_switch_cd > 0.0:
		return
	var act: Dictionary = _get_active_player()
	if act.is_empty():
		return
	var pred_b: Vector3 = _pred_ball_xz(0.25)
	var own_gx0: float = -HALF_X * _team_atk_dir(0)
	var act_d: float = (act["pos"] as Vector3).distance_to(pred_b)
	if act_d < 2.6:
		return

	var best_idx: int = _active_player_idx
	var best_d: float = INF
	for i in range(_players.size()):
		var p: Dictionary = _players[i]
		if int(p["team"]) != 0:
			continue
		var d: float = (p["pos"] as Vector3).distance_to(pred_b)
		if String(p["role"]) == "gk":
			if not (absf(_ball_pos.x - own_gx0) < 13.0 and d < 4.5):
				continue
		if d < best_d:
			best_d = d
			best_idx = i
	# Hysteresis 2.4m mencegah kedip-kedip bolak-balik saat 2 pemain hampir sama dekatnya
	if best_idx != _active_player_idx and best_d + 2.4 < act_d:
		_auto_switch_cd = 0.55
		_set_active_player(best_idx, false)


func _cele_mat(col: Color) -> StandardMaterial3D:
	var key: String = col.to_html(false)
	if _cele_mats.has(key):
		return _cele_mats[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	_cele_mats[key] = mat
	return mat

# Satu kepingan efek: mesh & material dipakai bersama; "wait" = jeda sebelum muncul, "g" = gravitasi, "grow" = laju membesar
func _cele_piece(origin: Vector3, col: Color, vel: Vector3, life: float, g: float = 9.5, wait: float = 0.0, sc: float = 1.0, ring: bool = false) -> void:
	var mi := MeshInstance3D.new()
	if ring:
		if _cele_ring == null:
			_cele_ring = TorusMesh.new()
			_cele_ring.inner_radius = 0.9
			_cele_ring.outer_radius = 1.0
			_cele_ring.rings = 24
			_cele_ring.ring_segments = 6
		mi.mesh = _cele_ring
	else:
		if _cele_box == null:
			_cele_box = BoxMesh.new()
			_cele_box.size = Vector3(0.22, 0.22, 0.06)
		mi.mesh = _cele_box
	mi.material_override = _cele_mat(col)
	mi.position = origin
	mi.scale = Vector3.ONE * sc
	mi.visible = wait <= 0.0
	add_child(mi)
	var e: Dictionary = {
		"node": mi,
		"vel": vel,
		"rv": Vector3.ZERO if ring else Vector3(randf_range(-10, 10), randf_range(-10, 10), randf_range(-10, 10)),
		"life": life,
		"g": g,
		"wait": wait,
	}
	if ring:
		e["grow"] = Vector3(11.0, 0.0, 11.0)
	_goal_confetti.append(e)

func _spawn_goal_celebration(origin: Vector3) -> void:
	# Selebrasi gol mengikuti item "Selebrasi" yang sedang dipakai pemain (Victory Shop / hadiah musim).
	# Gol lawan selalu memakai efek klasik. Mapping: klasik=konfeti, Badai Las=kembang api, Cyber Neon=cincin, Royal=hujan bintang.
	var celeb_id: String = "celeb_classic"
	if _goal_team == 0:
		if _selected_celeb != "":
			celeb_id = _selected_celeb
		else:
			var rc: Node = get_node_or_null("/root/RankingClient")
			if rc != null and rc.has_method("get_equipped_cosmetics"):
				celeb_id = String(rc.get_equipped_cosmetics().get("celeb", "celeb_classic"))
	_cele_kind = int(CELE_KIND.get(celeb_id, 0))
	var theme: Dictionary = BuddyCosmetics.celeb_theme(celeb_id if celeb_id != "celeb_lightning" else "celeb_cyberneon")
	var team_col: Color = TeamColors.palette(player_color_idx if _goal_team == 0 else enemy_color_idx)["main"]
	var gold := Color(1.0, 0.84, 0.16)
	if celeb_id != "celeb_classic":
		team_col = theme["accent"]
		gold = theme["rim"]
	var cols: Array = (theme["firework_cols"] as Array).duplicate()
	cols.append(team_col)

	if _cele_kind == 0:
		# Konfeti warna-warni menyembur dari gawang
		for _i in range(28):
			var ang: float = randf() * TAU
			var spd: float = randf_range(3.5, 8.5)
			_cele_piece(origin, cols[randi() % cols.size()], Vector3(cos(ang) * spd, randf_range(5.0, 10.5), sin(ang) * spd), randf_range(1.6, 2.4))
	elif _cele_kind == 1:
		# Kembang api: 3 letusan beruntun berwarna tim + emas
		for b_i in range(3):
			var c0 := Vector3(origin.x * 0.82, 5.5 + float(b_i) * 1.1, origin.z + (float(b_i) - 1.0) * 7.0)
			for _k in range(14):
				var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 1.0), randf_range(-1.0, 1.0)).normalized()
				_cele_piece(c0, team_col if _k % 2 == 0 else gold, d * randf_range(5.0, 7.5), 1.1, 5.0, 0.12 + float(b_i) * 0.42, 1.3)
	elif _cele_kind == 2:
		# Cincin kejut melebar di tanah + percikan kecil
		for r_i in range(3):
			_cele_piece(Vector3(origin.x, 0.2, origin.z), team_col if r_i != 1 else gold, Vector3.ZERO, 0.95, 0.0, float(r_i) * 0.22, 1.0, true)
		for _k in range(10):
			var ang2: float = randf() * TAU
			_cele_piece(origin, gold, Vector3(cos(ang2) * 5.0, randf_range(6.0, 9.0), sin(ang2) * 5.0), 1.5)
	elif _cele_kind == 3:
		# Hujan bintang emas dari atas lapangan
		for _k in range(30):
			var sp := Vector3(origin.x * 0.55 + randf_range(-11.0, 11.0), randf_range(8.5, 10.5), origin.z + randf_range(-14.0, 14.0))
			_cele_piece(sp, gold if _k % 3 != 0 else Color(1.0, 1.0, 1.0), Vector3(0.0, randf_range(-4.2, -3.0), 0.0), 2.8, 0.0, randf_range(0.0, 0.55), 1.4)
	else:
		# Badai Petir: 3 pilar kilat plasma + 24 percikan listrik cyan-putih-emas
		var elec_c := Color(0.22, 0.94, 1.0)
		var white_c := Color(0.95, 0.99, 1.0)
		for b_i in range(3):
			var bx: float = origin.x * 0.88 + (float(b_i) - 1.0) * 2.4
			var bz: float = origin.z + (float(b_i) - 1.0) * 4.5
			for s_i in range(6):
				_cele_piece(Vector3(bx + randf_range(-0.35, 0.35), 1.0 + float(s_i) * 1.45, bz), white_c if s_i % 2 == 0 else elec_c, Vector3(0.0, 3.2, 0.0), 0.85, 0.0, float(b_i) * 0.16, 1.8)
		for _k in range(24):
			var ang3: float = randf() * TAU
			var spd3: float = randf_range(5.5, 11.5)
			var col3: Color = elec_c if _k % 3 == 0 else (gold if _k % 3 == 1 else white_c)
			_cele_piece(origin + Vector3(0.0, 1.0, 0.0), col3, Vector3(cos(ang3) * spd3, randf_range(4.5, 10.0), sin(ang3) * spd3), randf_range(1.2, 2.0), 10.0, randf_range(0.0, 0.25), 1.25)

func _build_stadium() -> void:
	var sdef: Dictionary = BallCatalog.load_stadium_def(map_id)
	var is_dlc_stadium: bool = not sdef.is_empty()
	var mdef: Dictionary = MapLoader.load_map(map_id if not is_dlc_stadium else "island")
	var outer_cols: Dictionary = {
		"island": Color(0.14, 0.36, 0.52),
		"canyon": Color(0.32, 0.18, 0.12),
		"factory": Color(0.07, 0.09, 0.14),
		"arctic": Color(0.16, 0.28, 0.42),
	}
	# Atmosfer & pencahayaan khas tiap arena / stadion DLC
	var env_d: Dictionary = mdef.get("environment", {})
	var sky_mat := ProceduralSkyMaterial.new()
	if is_dlc_stadium:
		sky_mat.sky_top_color = MapLoader.color(sdef.get("sky_top", [0.08, 0.12, 0.28]))
		sky_mat.sky_horizon_color = MapLoader.color(sdef.get("sky_hor", [0.24, 0.42, 0.68]))
	else:
		sky_mat.sky_top_color = MapLoader.color(env_d.get("sky_top", [0.14, 0.28, 0.55]))
		sky_mat.sky_horizon_color = MapLoader.color(env_d.get("sky_hor", [0.48, 0.68, 0.88]))
	sky_mat.ground_bottom_color = sky_mat.sky_top_color.darkened(0.5)
	var sky := Sky.new(); sky.sky_material = sky_mat
	var env := Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.65
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)

	# Lantai dasar stadion luar sesuai gaya arena / DLC
	var outer := MeshInstance3D.new()
	var om := BoxMesh.new()
	om.size = Vector3(HALF_X * 2.0 + 58.0, 0.6, HALF_Z * 2.0 + 52.0)
	outer.mesh = om
	outer.position = Vector3(0, -0.45, 0)
	var omat := StandardMaterial3D.new()
	if is_dlc_stadium:
		omat.albedo_color = MapLoader.color(sdef.get("outer_color", [0.08, 0.12, 0.22]))
	else:
		omat.albedo_color = outer_cols.get(map_id, Color(0.10, 0.13, 0.20))
	omat.roughness = 0.86
	outer.material_override = omat
	add_child(outer)

	# Lapangan Street Football bertekstur gambar khusus per arena atau prosedural untuk DLC stadium
	var pitch_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF_X * 2.0 + 2.0, HALF_Z * 2.0 + 2.0)
	pitch_mi.mesh = pm
	pitch_mi.position = Vector3(0, 0.01, 0)
	var pmat := StandardMaterial3D.new()
	if is_dlc_stadium:
		var pc_col: Color = MapLoader.color(sdef.get("pitch_color", [0.10, 0.48, 0.26]))
		var st_col: Color = MapLoader.color(sdef.get("stripe_color", [0.14, 0.56, 0.30]))
		var ln_col: Color = MapLoader.color(sdef.get("line_color", [0.95, 0.98, 1.0]))
		pmat.albedo_texture = _make_procedural_pitch_tex(pc_col, st_col, ln_col)
		pmat.roughness = float(sdef.get("roughness", 0.65))
		pmat.metallic = float(sdef.get("metallic", 0.05))
	else:
		pmat.albedo_texture = PITCH_TEX.get(map_id, PITCH_TEX["island"])
		pmat.roughness = 0.72 if map_id != "arctic" else 0.28
		pmat.metallic = 0.12 if map_id == "factory" else 0.0
	pitch_mi.material_override = pmat
	add_child(pitch_mi)

	# Garis lapangan sudah menyatu rapi pada tekstur Street Football (pitch_*.png / prosedural DLC)

	# Papan LED Digital Perimeter Stadion (seperti stadion sepak bola profesional)
	_build_perimeter_leds()

	# Banner nama stadion diletakkan di lis atap tribun utara agar papan LED lapangan 100% bersih
	var banner_txt := Label3D.new()
	var custom_banner: String = String(sdef.get("banner_text", "")).strip_edges() if is_dlc_stadium else ""
	banner_txt.text = custom_banner if custom_banner != "" else "★  THE CUP TIP  ·  FUTSAL STADIUM 5v5  ·  NUFAT.ID  ★"
	banner_txt.position = Vector3(0, 8.65, -(HALF_Z + 2.55))
	banner_txt.font_size = 54
	banner_txt.outline_size = 10
	banner_txt.modulate = Color(1.0, 0.88, 0.20)
	add_child(banner_txt)

	# Gawang Kiri & Kanan lengkap dengan jaring 3D (warna neon ikut bertukar di Babak 2)
	var pal_a: Dictionary = TeamColors.palette(player_color_idx)
	var pal_b: Dictionary = TeamColors.palette(enemy_color_idx)
	_goal_mat_l = _build_goal(-HALF_X, pal_a["glow"], -1.0)
	_goal_mat_r = _build_goal(HALF_X, pal_b["glow"], 1.0)

	# Tribun Penonton 4 Tingkat + Penonton Bersorak + 4 Menara Lampu Sorot Stadion
	_build_grandstands_and_crowd(pal_a["main"], pal_b["main"])
	_build_floodlights()

func _build_perimeter_leds() -> void:
	_led_panels.clear()
	_led_rot_offset = 0
	_led_rot_timer = 0.0
	_led_flash_t = 0.0

	var casing_mat := StandardMaterial3D.new()
	casing_mat.albedo_color = Color(0.05, 0.07, 0.12)
	casing_mat.metallic = 0.45
	casing_mat.roughness = 0.40

	var rail_glow := StandardMaterial3D.new()
	rail_glow.albedo_color = Color(0.18, 0.78, 1.0)
	rail_glow.emission_enabled = true
	rail_glow.emission = Color(0.18, 0.78, 1.0)
	rail_glow.emission_energy_multiplier = 0.75

	# Rangka kabinet LED Utara (penuh sepanjang lapangan)
	var north_box := MeshInstance3D.new()
	var nbm := BoxMesh.new()
	nbm.size = Vector3(HALF_X * 2.0 + 3.0, 1.62, 0.68)
	north_box.mesh = nbm
	north_box.position = Vector3(0.0, 0.81, -HALF_Z - 1.22)
	north_box.material_override = casing_mat
	add_child(north_box)
	var north_trim := MeshInstance3D.new()
	var ntm := BoxMesh.new()
	ntm.size = Vector3(HALF_X * 2.0 + 3.0, 0.07, 0.72)
	north_trim.mesh = ntm
	north_trim.position = Vector3(0.0, 1.65, -HALF_Z - 1.22)
	north_trim.material_override = rail_glow
	add_child(north_trim)

	# Dinding selatan rendah & gelap agar tidak menghalangi kamera
	var south_box := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(HALF_X * 2.0 + 3.0, 0.78, 0.65)
	south_box.mesh = sbm
	south_box.position = Vector3(0.0, 0.39, HALF_Z + 1.22)
	south_box.material_override = casing_mat
	add_child(south_box)

	# 6 Panel LED Digital menyambung sepanjang sisi Utara (menghadap kamera +Z)
	var n_count: int = 6
	var total_w: float = HALF_X * 2.0 + 2.2
	var slot_w: float = total_w / float(n_count)
	for i in range(n_count):
		var cx: float = -total_w * 0.5 + slot_w * (float(i) + 0.5)
		_add_led_panel(Vector3(cx, 0.82, -HALF_Z - 0.86), 0.0, slot_w - 0.16, 1.46)

	# 4 Panel LED Digital di belakang gawang Barat & Timur (membelok di sudut lapangan seperti stadion asli)
	var wing_w: float = 12.6
	for side_x in [-1.0, 1.0]:
		var rot_y: float = PI * 0.5 if side_x < 0.0 else -PI * 0.5
		for side_z in [-1.0, 1.0]:
			var cz: float = side_z * 13.1
			var wx_box: float = side_x * (HALF_X + 1.45)
			var cbox := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(0.62, 1.62, wing_w + 0.30)
			cbox.mesh = cbm
			cbox.position = Vector3(wx_box, 0.81, cz)
			cbox.material_override = casing_mat
			add_child(cbox)
			var face_x: float = side_x * (HALF_X + 1.12)
			_add_led_panel(Vector3(face_x, 0.82, cz), rot_y, wing_w, 1.46)

	var sa: Node = get_node_or_null("/root/SponsorAds")
	if sa != null:
		if sa.has_signal("texture_ready") and not sa.is_connected("texture_ready", Callable(self, "_on_sponsor_tex_ready")):
			sa.connect("texture_ready", Callable(self, "_on_sponsor_tex_ready"))
		if sa.has_signal("ads_loaded") and not sa.is_connected("ads_loaded", Callable(self, "_on_sponsor_ads_loaded")):
			sa.connect("ads_loaded", Callable(self, "_on_sponsor_ads_loaded"))
	_refresh_perimeter_leds()

func _add_led_panel(pos: Vector3, rot_y: float, w: float, h: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	add_child(holder)

	# Lapisan latar LED bawaan (warna cerah ala stadion Eropa saat offline / belum ada gambar)
	var bg := MeshInstance3D.new()
	var bgm := QuadMesh.new()
	bgm.size = Vector2(w, h)
	bg.mesh = bgm
	var mat_fb := StandardMaterial3D.new()
	mat_fb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_fb.albedo_color = Color(0.04, 0.62, 0.92)
	bg.material_override = mat_fb
	holder.add_child(bg)

	var lbl := Label3D.new()
	lbl.text = "THE CUP TIP"
	lbl.font_size = 54
	lbl.outline_size = 8
	lbl.position = Vector3(0.0, 0.0, 0.025)
	holder.add_child(lbl)

	# Lapisan gambar sponsor dari Google Drive / Admin Panel
	var screen := MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(w, h)
	screen.mesh = sqm
	screen.position = Vector3(0.0, 0.0, 0.015)
	var mat_ad := StandardMaterial3D.new()
	mat_ad.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_ad.albedo_color = Color(1.0, 1.0, 1.0)
	screen.material_override = mat_ad
	screen.visible = false
	holder.add_child(screen)

	_led_panels.append({
		"bg": bg,
		"lbl": lbl,
		"screen": screen,
		"mat_fb": mat_fb,
		"mat_ad": mat_ad,
	})

func _on_sponsor_tex_ready(_ad_id: String, _tex: Texture2D) -> void:
	_refresh_perimeter_leds()

func _on_sponsor_ads_loaded(_ads: Array) -> void:
	_refresh_perimeter_leds()

func _refresh_perimeter_leds() -> void:
	if _led_panels.is_empty():
		return
	var items: Array = []
	var sa: Node = get_node_or_null("/root/SponsorAds")
	if sa != null and sa.has_method("get_billboard_items"):
		items = sa.get_billboard_items("billboard")

	var fallbacks: Array = [
		{"bg": Color(0.04, 0.62, 0.92), "fg": Color(1.0, 1.0, 1.0), "out": Color(0.02, 0.20, 0.38), "txt": "THE CUP TIP  ·  5v5"},
		{"bg": Color(0.95, 0.96, 0.98), "fg": Color(0.86, 0.12, 0.16), "out": Color(1.0, 1.0, 1.0), "txt": "NUFAT.ID  ·  OFFICIAL"},
		{"bg": Color(0.06, 0.24, 0.68), "fg": Color(1.0, 0.84, 0.18), "out": Color(0.02, 0.08, 0.26), "txt": "CUP BALL STADIUM"},
		{"bg": Color(0.04, 0.54, 0.34), "fg": Color(1.0, 1.0, 1.0), "out": Color(0.02, 0.22, 0.12), "txt": "SPONSOR LED READY"},
	]

	for i in range(_led_panels.size()):
		var p: Dictionary = _led_panels[i]
		var screen: MeshInstance3D = p["screen"] as MeshInstance3D
		var bg: MeshInstance3D = p["bg"] as MeshInstance3D
		var lbl: Label3D = p["lbl"] as Label3D
		var mat_ad: StandardMaterial3D = p["mat_ad"] as StandardMaterial3D
		var mat_fb: StandardMaterial3D = p["mat_fb"] as StandardMaterial3D
		if not is_instance_valid(screen):
			continue
		if not items.is_empty():
			var it: Dictionary = items[(i + _led_rot_offset) % items.size()]
			var tex: Texture2D = it.get("tex", null) as Texture2D
			if tex != null:
				mat_ad.albedo_texture = tex
				screen.visible = true
				bg.visible = false
				lbl.visible = false
				if sa != null and sa.has_method("mark_billboard_impression"):
					sa.mark_billboard_impression(String(it.get("id", "")), "billboard")
				continue
		# Mode fallback LED stadion berwarna (saat offline atau gambar belum tersedia)
		var fb: Dictionary = fallbacks[(i + _led_rot_offset) % fallbacks.size()]
		mat_fb.albedo_color = fb["bg"] as Color
		lbl.text = String(fb["txt"])
		lbl.modulate = fb["fg"] as Color
		lbl.outline_modulate = fb["out"] as Color
		screen.visible = false
		bg.visible = true
		lbl.visible = true

func _exit_tree() -> void:
	var sa: Node = get_node_or_null("/root/SponsorAds")
	if sa != null:
		if sa.is_connected("texture_ready", Callable(self, "_on_sponsor_tex_ready")):
			sa.disconnect("texture_ready", Callable(self, "_on_sponsor_tex_ready"))
		if sa.is_connected("ads_loaded", Callable(self, "_on_sponsor_ads_loaded")):
			sa.disconnect("ads_loaded", Callable(self, "_on_sponsor_ads_loaded"))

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

func _build_goal(gx: float, glow_col: Color, out_dir: float) -> StandardMaterial3D:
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
	return gmat

func _refresh_goal_colors() -> void:
	var pal_a: Dictionary = TeamColors.palette(player_color_idx)
	var pal_b: Dictionary = TeamColors.palette(enemy_color_idx)
	var col_l: Color = pal_a["glow"] if _half == 1 else pal_b["glow"]
	var col_r: Color = pal_b["glow"] if _half == 1 else pal_a["glow"]
	if _goal_mat_l != null:
		_goal_mat_l.albedo_color = col_l
		_goal_mat_l.emission = col_l
	if _goal_mat_r != null:
		_goal_mat_r.albedo_color = col_r
		_goal_mat_r.emission = col_r

func _make_procedural_pitch_tex(base_col: Color, stripe_col: Color, line_col: Color) -> ImageTexture:
	var w: int = 256
	var h: int = 160
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var stripe_idx: int = int(x / 16)
			var col: Color = base_col if (stripe_idx % 2 == 0) else stripe_col
			# Batas lapangan, garis tengah, lingkaran tengah, & kotak penalti kiri/kanan
			var border_x: bool = (x >= 8 and x <= w - 9) and (y == 8 or y == 9 or y == h - 9 or y == h - 10)
			var border_y: bool = (y >= 8 and y <= h - 9) and (x == 8 or x == 9 or x == w - 9 or x == w - 10)
			var mid_line: bool = (y >= 8 and y <= h - 9) and (x == w / 2 or x == w / 2 - 1)
			var dx: float = float(x) - float(w) * 0.5
			var dy: float = float(y) - float(h) * 0.5
			var r: float = sqrt(dx * dx + dy * dy)
			var center_ring: bool = absf(r - 24.0) < 1.35 or r < 2.6
			var pen_top_bot: bool = (y == 36 or y == 37 or y == h - 37 or y == h - 38) and (x <= 46 or x >= w - 47) and x >= 8 and x <= w - 9
			var pen_vert: bool = (y >= 36 and y <= h - 37) and (x == 45 or x == 46 or x == w - 46 or x == w - 47)
			if border_x or border_y or mid_line or center_ring or pen_top_bot or pen_vert:
				col = line_col
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_ball_material(skin_id: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if skin_id == "ball_classic":
		mat.albedo_texture = BALL_TEX
		mat.albedo_color = Color(1.0, 1.0, 1.0)
		mat.roughness = 0.30
		return mat

	var w: int = 128
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v: float = float(y) / float(h)
		for x in range(w):
			var u: float = float(x) / float(w)
			var c := Color(1, 1, 1)
			var cell_x: int = int(u * 8.0)
			var cell_y: int = int(v * 4.0)
			var fx: float = fposmod(u * 8.0, 1.0)
			var fy: float = fposmod(v * 4.0, 1.0)
			var edge: bool = fx < 0.08 or fx > 0.92 or fy < 0.10 or fy > 0.90
			var checker: bool = ((cell_x + cell_y) % 2) == 0
			if skin_id == "ball_gold":
				c = Color(1.0, 0.84, 0.24) if checker else Color(0.96, 0.92, 0.78)
				if edge:
					c = Color(0.62, 0.42, 0.08)
			elif skin_id == "ball_cyber":
				c = Color(0.05, 0.08, 0.16)
				if edge:
					c = Color(0.14, 0.96, 1.0) if checker else Color(1.0, 0.22, 0.78)
				elif absf(fx - 0.5) < 0.09 and absf(fy - 0.5) < 0.09:
					c = Color(0.24, 1.0, 0.82)
			elif skin_id == "ball_magma":
				var wave: float = sin(u * TAU * 4.0 + sin(v * TAU * 3.0) * 1.4)
				c = Color(0.10, 0.06, 0.06)
				if absf(wave) < 0.22 or edge:
					c = Color(1.0, 0.38, 0.06) if absf(wave) < 0.12 else Color(1.0, 0.76, 0.14)
			elif skin_id == "ball_frost":
				c = Color(0.55, 0.88, 1.0) if checker else Color(0.86, 0.96, 1.0)
				if edge:
					c = Color(0.18, 0.62, 0.94)
			else: # ball_galaxy
				var swirl: float = sin(u * TAU * 3.0 + v * TAU * 2.0)
				c = Color(0.12, 0.06, 0.28).lerp(Color(0.56, 0.18, 0.84), 0.5 + 0.5 * swirl)
				if ((x * 37 + y * 17) % 53) == 0:
					c = Color(1.0, 0.92, 0.58)
				elif edge:
					c = Color(0.28, 0.82, 1.0)
			img.set_pixel(x, y, c)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	mat.albedo_texture = tex
	if skin_id == "ball_gold":
		mat.metallic = 0.85
		mat.roughness = 0.22
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.78, 0.18)
		mat.emission_energy_multiplier = 0.35
	elif skin_id == "ball_cyber":
		mat.metallic = 0.40
		mat.roughness = 0.26
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 1.45
	elif skin_id == "ball_magma":
		mat.roughness = 0.42
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 1.55
	elif skin_id == "ball_frost":
		mat.metallic = 0.35
		mat.roughness = 0.16
		mat.emission_enabled = true
		mat.emission = Color(0.28, 0.86, 1.0)
		mat.emission_energy_multiplier = 0.45
	else: # ball_galaxy
		mat.metallic = 0.45
		mat.roughness = 0.24
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 1.25
	return mat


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
	mi.material_override = _make_ball_material(_ball_skin)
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
			"dash_t": 0.0,
			"dash_dir": Vector3.ZERO,
			"evade_t": 0.0,
			"kick_cd": 0.0,
			"touch_cd": 0.0,
			"tackle_cd": 0.0,
			"tackle_t": 0.0,
			"ai_dec_t": 0.0,
			"lean": 0.0,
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
	_ball_carrier = -1
	_steal_cd = 0.0
	_last_pass_target = -1
	_last_pass_t = 0.0
	_auto_switch_cd = 0.0
	_aim_dir = Vector2(_team_atk_dir(0), 0.0)
	_ball_node.position = _ball_pos
	var side_mul: float = 1.0 if _half == 1 else -1.0
	for i in range(_players.size()):
		var p: Dictionary = _players[i]
		var hp: Vector3 = p["home"]
		p["pos"] = Vector3(hp.x * side_mul, 0.0, hp.z * side_mul)
		p["vel"] = Vector3.ZERO
		p["yaw"] = PI * 0.5 * _team_atk_dir(int(p["team"]))
		p["dash_cd"] = 0.0
		p["dash_t"] = 0.0
		p["dash_dir"] = Vector3.ZERO
		p["evade_t"] = 0.0
		p["kick_cd"] = 0.0
		p["touch_cd"] = 0.0
		p["ai_dec_t"] = 0.0
		p["lean"] = 0.0
		var nd: Node3D = p["node"]
		nd.position = p["pos"]
		nd.rotation = Vector3(0.0, float(p["yaw"]), 0.0)
	_refresh_goal_colors()
	_set_active_player(0, false)

func _launch_ball(dir2: Vector2, power: float, loft_y: float = 3.0) -> void:
	var d: Vector2 = dir2.normalized()
	if d.length_squared() < 0.01:
		d = Vector2(1.0, 0.0)
	_ball_vel = Vector3(d.x * power, maxf(_ball_vel.y, loft_y), d.y * power)

func _kick_ball_from(p: Dictionary, power: float, aim_override: Vector2 = Vector2.ZERO, mode: String = "auto") -> void:
	var b2 := Vector2(_ball_pos.x, _ball_pos.z)
	var p2 := Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z)
	var p_idx: int = _players.find(p)
	var is_carrier: bool = (_ball_carrier >= 0 and _ball_carrier == p_idx)
	if is_carrier or b2.distance_to(p2) < BALL_RADIUS + 2.55:
		_ball_carrier = -1
		var dir2: Vector2 = aim_override
		if dir2.length_squared() < 0.04:
			dir2 = _aim_dir
		if dir2.length_squared() < 0.04:
			dir2 = Vector2(sin(float(p["yaw"])), cos(float(p["yaw"])))
		if dir2.length_squared() < 0.01:
			dir2 = (b2 - p2).normalized()
		dir2 = dir2.normalized()

		var final_pwr: float = power
		var loft: float = 4.6 if power > 25.0 else 2.2

		# Aim-assist cerdas untuk user: oper halus ke rekan searah bidikan, atau tembak tajam ke mulut gawang
		if bool(p["is_player"]) and mode != "shoot":
			var pos3: Vector3 = p["pos"]
			var atk0: float = _team_atk_dir(0)
			var enemy_gx: float = HALF_X * atk0
			var dist_enemy_g: float = absf(enemy_gx - pos3.x)
			var best_mate_idx: int = -1
			var best_dot: float = 0.88 if mode == "auto" else 0.45
			var best_lead2 := Vector2.ZERO
			if dist_enemy_g > 18.0 or mode == "pass":
				for i in range(_players.size()):
					var m: Dictionary = _players[i]
					if int(m["team"]) != 0 or i == p_idx or String(m["role"]) == "gk":
						continue
					var mp: Vector3 = m["pos"]
					var mv: Vector3 = m["vel"]
					var lead := Vector2(mp.x + mv.x * 0.30, mp.z + mv.z * 0.30)
					var to_m: Vector2 = lead - p2
					var md: float = to_m.length()
					if md < 4.5 or md > 28.0:
						continue
					var dt: float = to_m.normalized().dot(dir2)
					if dt > best_dot:
						best_dot = dt
						best_mate_idx = i
						best_lead2 = to_m.normalized()
			if best_mate_idx >= 0:
				dir2 = dir2.lerp(best_lead2, 0.38).normalized()
				var dist_m: float = p2.distance_to(Vector2((_players[best_mate_idx]["pos"] as Vector3).x, (_players[best_mate_idx]["pos"] as Vector3).z))
				final_pwr = clampf(dist_m * 1.24, 19.5, 28.5)
				loft = 2.0
				_last_pass_target = best_mate_idx
				_last_pass_t = 1.25
			elif mode == "pass":
				# Tidak ada rekan searah bidikan: oper datar ke depan agar bola tetap mengalir
				final_pwr = 20.8
				loft = 1.8
			elif dist_enemy_g < 22.0 and dir2.x * atk0 > 0.45:
				# Dekat gawang lawan & membidik ke gawang -> bantu jaga bidikan masuk area tiang gawang
				var t_goal: float = absf(enemy_gx - p2.x) / maxf(absf(dir2.x), 0.25)
				var pred_z: float = p2.y + dir2.y * t_goal
				if absf(pred_z) > GOAL_HALF_Z * 0.88 and absf(pred_z) < GOAL_HALF_Z + 4.5:
					var clamped_z: float = clampf(pred_z, -GOAL_HALF_Z * 0.86, GOAL_HALF_Z * 0.86)
					var to_goal2 := (Vector2(enemy_gx, clamped_z) - p2).normalized()
					dir2 = dir2.lerp(to_goal2, 0.52).normalized()
				loft = 4.4
		elif mode == "shoot":
			loft = 4.4

		# Pisahkan bola sedikit di depan kaki agar meluncur bersih
		var min_sep: float = BALL_RADIUS + 1.05
		_ball_pos.x = p2.x + dir2.x * min_sep
		_ball_pos.z = p2.y + dir2.y * min_sep
		_launch_ball(dir2, final_pwr, loft)
		p["touch_cd"] = 0.28
		_steal_cd = 0.20
		_play_sfx("build", 0.3)
	elif bool(p["is_player"]) and _ball_carrier >= 0 and _ball_carrier < _players.size():
		# Saat bertahan & menekan Tendang di dekat pembawa bola lawan -> lakukan tekel lunge cepat!
		var car: Dictionary = _players[_ball_carrier]
		if int(car["team"]) != 0:
			var to_b := Vector3(_ball_pos.x - (p["pos"] as Vector3).x, 0.0, _ball_pos.z - (p["pos"] as Vector3).z)
			if to_b.length() < 3.6 and to_b.length_squared() > 0.01:
				p["dash_dir"] = to_b.normalized()
				p["dash_t"] = 0.16
				_play_sfx("switch", 0.35)

# ---------------------------------------------------------------- tombol aksi tetap: TEMBAK / OPER / REBUT
func _is_user_ball_nearby(p: Dictionary) -> bool:
	var p_idx: int = _players.find(p)
	if p_idx >= 0 and _ball_carrier == p_idx:
		return true
	var pp: Vector3 = p["pos"]
	return _ball_carrier < 0 and Vector2(_ball_pos.x - pp.x, _ball_pos.z - pp.z).length() < BALL_RADIUS + 2.55

# Arah tembakan: SELALU tepat sasaran ke gawang lawan (sisi yang jauh dari kiper), joystick tidak memengaruhi
func _shoot_dir(p: Dictionary) -> Vector2:
	var pp: Vector3 = p["pos"]
	var p2 := Vector2(pp.x, pp.z)
	var gx: float = HALF_X * _team_atk_dir(int(p["team"]))
	var gk_z: float = 0.0
	for m in _players:
		if int(m["team"]) != int(p["team"]) and String(m["role"]) == "gk":
			gk_z = (m["pos"] as Vector3).z
	var tz: float = GOAL_HALF_Z * 0.72 * (-1.0 if gk_z > 0.0 else 1.0)
	return (Vector2(gx, tz) - p2).normalized()

const SHOOT_MIN_PWR := 26.0
const SHOOT_MAX_PWR := 42.5
const SHOOT_FULL_T := 0.85   # detik menahan sampai tenaga penuh

func _do_shoot(p: Dictionary, power: float = 35.0) -> void:
	p["kick_cd"] = 0.38
	var d: Vector2 = _shoot_dir(p) if _is_user_ball_nearby(p) else _aim_dir
	_kick_ball_from(p, power, d, "shoot")

# Lepas tombol TEMBAK: makin lama ditahan makin kencang
func _end_shoot_charge() -> void:
	if not _shoot_charging:
		return
	_shoot_charging = false
	var p: Dictionary = _get_active_player()
	if p.is_empty() or float(p["kick_cd"]) > 0.0 or not _is_user_ball_nearby(p):
		_shoot_charge = 0.0
		return
	var t: float = clampf(_shoot_charge / SHOOT_FULL_T, 0.0, 1.0)
	_shoot_charge = 0.0
	_do_shoot(p, lerpf(SHOOT_MIN_PWR, SHOOT_MAX_PWR, t))

# UMPAN TEROBOSAN: bola dikirim ke ruang di depan rekan yang paling bebas (rekan berlari menyambut)
func _do_through_ball(p: Dictionary) -> void:
	var mate: Dictionary = _find_open_teammate(p, false)
	var atk: float = _team_atk_dir(int(p["team"]))
	var p3: Vector3 = p["pos"]
	var dir2: Vector2
	var pwr: float = 22.0
	if not mate.is_empty():
		var lead: Vector3 = (mate["pos"] as Vector3) + (mate["vel"] as Vector3) * 0.5 + Vector3(atk * 5.0, 0.0, 0.0)
		lead.x = clampf(lead.x, -HALF_X + 2.0, HALF_X - 2.0)
		lead.z = clampf(lead.z, -HALF_Z + 2.0, HALF_Z - 2.0)
		dir2 = Vector2(lead.x - p3.x, lead.z - p3.z)
		pwr = clampf(dir2.length() * 1.1, 17.0, 26.0)
		_last_pass_target = _players.find(mate)
		_last_pass_t = 1.4
		dir2 = dir2.normalized()
	else:
		dir2 = Vector2(atk, 0.0)
	p["kick_cd"] = 0.34
	_ball_carrier = -1
	_ball_pos.x = p3.x + dir2.x * (BALL_RADIUS + 1.05)
	_ball_pos.z = p3.z + dir2.y * (BALL_RADIUS + 1.05)
	_launch_ball(dir2, pwr, 1.6)
	p["touch_cd"] = 0.30
	_steal_cd = 0.20
	_play_sfx("switch", -1.0)

func _do_pass(p: Dictionary) -> void:
	if not _is_user_ball_nearby(p):
		return
	p["kick_cd"] = 0.30
	_kick_ball_from(p, 20.0, _aim_dir, "pass")

# REBUT: saat bola dikuasai lawan / bola lepas -> pemain tim terdekat meluncur menekel, jangkauan rebut diperlebar
func _do_tackle(p: Dictionary) -> void:
	if float(p["tackle_cd"]) > 0.0:
		return
	var tgt: Vector3 = Vector3(_ball_pos.x + _ball_vel.x * 0.2, 0.0, _ball_pos.z + _ball_vel.z * 0.2)
	if _ball_carrier >= 0 and _ball_carrier < _players.size():
		var car: Dictionary = _players[_ball_carrier]
		if int(car["team"]) == 0:
			return   # bola sudah dikuasai timmu sendiri
		tgt = (car["pos"] as Vector3) + (car["vel"] as Vector3) * 0.18
	# Serahkan ke rekan (non-kiper) yang paling dekat dengan bola agar tekel selalu dari yang terdekat
	var cur_i: int = _players.find(p)
	var best_i: int = cur_i
	var best_d: float = Vector2((p["pos"] as Vector3).x - tgt.x, (p["pos"] as Vector3).z - tgt.z).length()
	for i in range(_players.size()):
		var m: Dictionary = _players[i]
		if int(m["team"]) != 0 or String(m["role"]) == "gk":
			continue
		var md: float = Vector2((m["pos"] as Vector3).x - tgt.x, (m["pos"] as Vector3).z - tgt.z).length()
		if md + 2.0 < best_d:
			best_d = md
			best_i = i
	var who: Dictionary = p
	if best_i != cur_i and best_i >= 0:
		_auto_switch_cd = 0.45
		_set_active_player(best_i, false)
		who = _players[best_i]
	var wp: Vector3 = who["pos"]
	var to_t := Vector3(tgt.x - wp.x, 0.0, tgt.z - wp.z)
	if to_t.length_squared() < 0.04:
		to_t = Vector3(sin(float(who["yaw"])), 0.0, cos(float(who["yaw"])))
	who["dash_dir"] = to_t.normalized()
	who["dash_t"] = 0.30
	who["tackle_t"] = 0.5
	who["tackle_cd"] = 1.4
	_play_sfx("switch", 0.2)

# Tombol menyala sesuai situasi: TEMBAK/OPER saat pegang bola, REBUT saat bola lepas / dikuasai lawan
func _update_action_glow() -> void:
	if _touch_pad == null or _players.is_empty():
		return
	var p: Dictionary = _get_active_player()
	if p.is_empty():
		return
	var has_ball: bool = _is_user_ball_nearby(p)
	var opp_ball: bool = _ball_carrier >= 0 and _ball_carrier < _players.size() and int(_players[_ball_carrier]["team"]) != 0
	_touch_pad.set_button_glow("shoot", has_ball)
	_touch_pad.set_button_glow("pass", has_ball or opp_ball or _ball_carrier < 0)
	# Tombol OPER berubah jadi REBUT (ikon tekel, biru) saat tidak memegang bola
	if has_ball != _pass_btn_attack:
		_pass_btn_attack = has_ball
		if has_ball:
			_touch_pad.update_button("pass", "", Color(0.96, 0.74, 0.14), "pass")
		else:
			_touch_pad.update_button("pass", "", Color(0.20, 0.50, 0.94), "tackle")
	if has_ball != _switch_btn_through:
		_switch_btn_through = has_ball
		if has_ball:
			_touch_pad.update_button("switch", "", Color(0.16, 0.72, 0.96), "dash")   # UMPAN TEROBOSAN
		else:
			_touch_pad.update_button("switch", "", Color(0.62, 0.32, 0.96), "switch")  # GANTI pemain
	if _shoot_charging:
		_touch_pad.set_button_fill("shoot", _shoot_charge / SHOOT_FULL_T, false)
	else:
		_touch_pad.set_button_fill("shoot", 0.0, false)
	if has_ball:
		_touch_pad.set_button_fill("pass", 1.0, false)
	else:
		var cd: float = float(p["tackle_cd"])
		_touch_pad.set_button_fill("pass", 1.0 - clampf(cd / 1.4, 0.0, 1.0), cd > 0.0)

func _get_team_gk_z(team_id: int) -> float:
	for p in _players:
		if int(p["team"]) == team_id and String(p["role"]) == "gk":
			return (p["pos"] as Vector3).z
	return 0.0

func _is_pass_lane_clear(from_p: Vector3, to_p: Vector3, team_id: int) -> bool:
	var seg: Vector3 = to_p - from_p
	seg.y = 0.0
	var seg_len_sq: float = seg.length_squared()
	if seg_len_sq < 1.0:
		return true
	for opp in _players:
		if int(opp["team"]) == team_id:
			continue
		var op: Vector3 = opp["pos"]
		var rel: Vector3 = op - from_p
		rel.y = 0.0
		var t: float = rel.dot(seg) / seg_len_sq
		if t > 0.14 and t < 0.90:
			var proj: Vector3 = from_p + seg * t
			if Vector2(op.x - proj.x, op.z - proj.z).length() < 2.25:
				return false
	return true

func _find_open_teammate(passer: Dictionary, allow_lateral: bool = false) -> Dictionary:
	var t: int = int(passer["team"])
	var dir_x: float = _team_atk_dir(t)
	var p_pos: Vector3 = passer["pos"]
	var best: Dictionary = {}
	var best_score: float = -999.0
	for p in _players:
		if int(p["team"]) != t or p == passer or String(p["role"]) == "gk":
			continue
		var m_pos: Vector3 = p["pos"]
		var advance: float = (m_pos.x - p_pos.x) * dir_x
		if not allow_lateral and advance < 1.2:
			continue
		if allow_lateral and advance < -4.5:
			continue
		var dist: float = p_pos.distance_to(m_pos)
		if dist < 4.0 or dist > 32.0:
			continue
		var lane_ok: bool = _is_pass_lane_clear(p_pos, m_pos, t)
		if not lane_ok and not allow_lateral:
			continue
		# Hitung ruang kosong di sekitar rekan dari lawan terdekat
		var nearest_opp: float = 18.0
		for opp in _players:
			if int(opp["team"]) == t:
				continue
			nearest_opp = minf(nearest_opp, (opp["pos"] as Vector3).distance_to(m_pos))
		var score: float = advance * 0.90 + nearest_opp * 1.45 - absf(dist - 13.5) * 0.22
		if not lane_ok:
			score -= 10.0
		if bool(p["is_player"]):
			score += 9.5
		if score > best_score:
			best_score = score
			best = p
	return best

func _update_ai_carrier(idx: int, p: Dictionary, spd: float, delta: float) -> Vector3:
	# AI cerdas saat menguasai/dribble bola: cari ruang, gocek bek, oper jalur bebas, atau tembak sudut kosong!
	p["ai_dec_t"] = maxf(0.0, float(p["ai_dec_t"]) - delta)
	var team: int = int(p["team"])
	var role: String = String(p["role"])
	var atk_dir: float = _team_atk_dir(team)
	var enemy_goal_x: float = HALF_X * atk_dir
	var pos: Vector3 = p["pos"]
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)

	# KIPER memegang bola -> tahan sejenak lalu distribusi aman ke rekan paling bebas
	if role == "gk":
		if float(p["ai_dec_t"]) <= 0.0:
			var wing_mate: Dictionary = _find_open_teammate(p, true)
			var dir3: Vector3
			if not wing_mate.is_empty():
				var lead: Vector3 = (wing_mate["pos"] as Vector3) + (wing_mate["vel"] as Vector3) * 0.35 + Vector3(atk_dir * 3.5, 0.0, 0.0)
				dir3 = (lead - b_xz).normalized()
			else:
				dir3 = Vector3(atk_dir, 0.0, randf_range(-0.48, 0.48)).normalized()
			_ball_carrier = -1
			_ball_pos.x = pos.x + dir3.x * (BALL_RADIUS + 1.15)
			_ball_pos.z = pos.z + dir3.z * (BALL_RADIUS + 1.15)
			_launch_ball(Vector2(dir3.x, dir3.z), 23.0, 4.4)
			p["touch_cd"] = 0.42
			_steal_cd = 0.24
			_play_sfx("build", -2.0)
			return Vector3.ZERO
		return Vector3(atk_dir * 3.5, 0.0, 0.0)

	# Analisa situasi lapangan: jarak gawang, tekanan lawan, & apakah jalur tembak terblokir
	var dist_to_goal: float = absf(enemy_goal_x - pos.x)
	var to_goal_dir: Vector3 = (Vector3(enemy_goal_x, 0.0, 0.0) - pos).normalized()
	var nearest_opp_d: float = 99.0
	var nearest_opp_pos: Vector3 = Vector3.ZERO
	var lane_blocked: bool = false
	var repel := Vector3.ZERO

	for opp in _players:
		if int(opp["team"]) == team:
			continue
		var op: Vector3 = opp["pos"]
		var rel: Vector3 = op - pos
		rel.y = 0.0
		var d: float = rel.length()
		if d < nearest_opp_d:
			nearest_opp_d = d
			nearest_opp_pos = op
		if String(opp["role"]) != "gk" and d < 8.5 and d > 0.1 and rel.normalized().dot(to_goal_dir) > 0.84:
			lane_blocked = true
		if d < 6.2 and d > 0.1:
			repel -= rel.normalized() * ((6.2 - d) / 6.2)

	# Evaluasi keputusan aksi setiap interval singkat
	if float(p["ai_dec_t"]) <= 0.0:
		var dec_cd: float = 0.34 if difficulty == "easy" else (0.16 if difficulty == "hard" else 0.24)
		p["ai_dec_t"] = dec_cd

		# Perintah cepat user: OPER!
		if team == 0 and _squad_order == "pass":
			var active_p: Dictionary = _get_active_player()
			if not active_p.is_empty() and active_p != p:
				var lead_u: Vector3 = (active_p["pos"] as Vector3) + (active_p["vel"] as Vector3) * 0.35
				var d_u: Vector3 = (lead_u - b_xz).normalized()
				_ball_carrier = -1
				_ball_pos.x = pos.x + d_u.x * (BALL_RADIUS + 1.05)
				_ball_pos.z = pos.z + d_u.z * (BALL_RADIUS + 1.05)
				_launch_ball(Vector2(d_u.x, d_u.z), clampf(b_xz.distance_to(lead_u) * 1.06, 16.0, 23.0), 2.2)
				p["touch_cd"] = 0.34
				_steal_cd = 0.22
				_last_pass_target = _active_player_idx
				_last_pass_t = 1.1
				_play_sfx("switch", -2.0)
				return Vector3.ZERO

		# 1. TEMBAK TERARAH ke sudut kosong jauh dari kiper lawan
		var shoot_range: float = 19.5 if difficulty == "easy" else (23.5 if difficulty == "hard" else 21.5)
		if dist_to_goal < shoot_range and (not lane_blocked or dist_to_goal < 12.5):
			var opp_gk_z: float = _get_team_gk_z(1 - team)
			var aim_z: float = (-GOAL_HALF_Z + 1.15) if opp_gk_z > 0.15 else (GOAL_HALF_Z - 1.15)
			var spread: float = 1.35 if difficulty == "easy" else (0.24 if difficulty == "hard" else 0.55)
			aim_z = clampf(aim_z + randf_range(-spread, spread), -GOAL_HALF_Z + 0.65, GOAL_HALF_Z - 0.65)
			var shot_d: Vector3 = (Vector3(enemy_goal_x, 0.0, aim_z) - b_xz).normalized()
			var shot_pwr: float = (23.0 if difficulty == "easy" else (27.5 if difficulty == "hard" else 25.5)) + float(cup_round - 1) * 0.9
			_ball_carrier = -1
			_ball_pos.x = pos.x + shot_d.x * (BALL_RADIUS + 1.05)
			_ball_pos.z = pos.z + shot_d.z * (BALL_RADIUS + 1.05)
			_launch_ball(Vector2(shot_d.x, shot_d.z), shot_pwr, 4.1)
			p["touch_cd"] = 0.38
			_steal_cd = 0.22
			_play_sfx("build", -1.5)
			return Vector3.ZERO

		# 2. OPER CERDAS / THROUGH-BALL jika ditekan atau ada rekan jauh lebih bebas di depan
		var want_pass: bool = (nearest_opp_d < 5.0) or lane_blocked or (dist_to_goal > 22.0 and randf() < 0.45)
		if want_pass:
			var mate: Dictionary = _find_open_teammate(p, nearest_opp_d < 4.5 or lane_blocked)
			if not mate.is_empty():
				var lead_m: Vector3 = (mate["pos"] as Vector3) + (mate["vel"] as Vector3) * 0.40 + Vector3(atk_dir * 2.6, 0.0, 0.0)
				var pass_d: Vector3 = (lead_m - b_xz).normalized()
				var pass_pwr: float = clampf(b_xz.distance_to(lead_m) * 1.06, 15.5, 23.0)
				_ball_carrier = -1
				_ball_pos.x = pos.x + pass_d.x * (BALL_RADIUS + 1.05)
				_ball_pos.z = pos.z + pass_d.z * (BALL_RADIUS + 1.05)
				_launch_ball(Vector2(pass_d.x, pass_d.z), pass_pwr, 2.0)
				p["touch_cd"] = 0.34
				_steal_cd = 0.22
				if team == 0:
					_last_pass_target = _players.find(mate)
					_last_pass_t = 1.2
				_play_sfx("switch", -3.0)
				return Vector3.ZERO

		# 3. AI GOCEK (Skill-Burst menyamping) jika dihadang bek & cooldown siap
		if nearest_opp_d < 4.8 and float(p["dash_cd"]) <= 0.0 and difficulty != "easy":
			var side_sign: float = -1.0 if nearest_opp_pos.z > pos.z else 1.0
			if absf(pos.z + side_sign * 4.0) > HALF_Z - 2.5:
				side_sign = -side_sign
			var g_dir := Vector3(atk_dir * 0.78, 0.0, side_sign * 0.62).normalized()
			p["dash_dir"] = g_dir
			p["dash_t"] = 0.24
			p["evade_t"] = 0.26
			p["dash_cd"] = 2.0 if difficulty == "hard" else 2.6
			return g_dir * spd * 1.35

	# 4. DRIBBLE MENGHINDAR (Evasive Dribble Steering) maju ke arah gawang sambil jauhi bek & garis pinggir
	var goal_aim_z: float = clampf(pos.z * 0.45, -GOAL_HALF_Z * 0.75, GOAL_HALF_Z * 0.75)
	var steer: Vector3 = (Vector3(enemy_goal_x, 0.0, goal_aim_z) - pos).normalized()
	steer += repel * 0.85
	if absf(pos.z) > HALF_Z - 3.5:
		steer.z -= signf(pos.z) * 0.9
	steer.y = 0.0
	if steer.length_squared() < 0.01:
		steer = Vector3(atk_dir, 0.0, 0.0)
	return steer.normalized() * spd * 0.96

func _pick_team_pressers(team_id: int, pred_ball: Vector3) -> Array:
	# Kembalikan [primary_chaser, secondary_support] dari AI outfield terdekat ke posisi prediksi bola
	var list: Array = []
	var user_close: bool = false
	if team_id == 0:
		var up: Dictionary = _get_active_player()
		if not up.is_empty() and ((_ball_carrier == _active_player_idx) or (up["pos"] as Vector3).distance_to(pred_ball) < 5.8):
			user_close = true
	for i in range(_players.size()):
		var p: Dictionary = _players[i]
		if int(p["team"]) != team_id or bool(p["is_player"]) or String(p["role"]) == "gk" or i == _ball_carrier:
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
	if _ball_carrier >= 0 and _ball_carrier < _players.size():
		return int(_players[_ball_carrier]["team"]) == team_id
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
	var own_goal_x: float = -HALF_X * _team_atk_dir(team_id)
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

	# Rotasi otomatis papan LED digital perimeter setiap 7.5 detik (dengan efek transisi LED halus)
	if not _led_panels.is_empty():
		_led_rot_timer += delta
		if _led_rot_timer >= LED_ROTATE_SEC:
			_led_rot_timer = 0.0
			_led_rot_offset += 1
			_led_flash_t = 0.24
			_refresh_perimeter_leds()
		if _led_flash_t > 0.0:
			_led_flash_t = maxf(0.0, _led_flash_t - delta)
			var k_bright: float = 1.0 + (_led_flash_t / 0.24) * 0.45
			var c_mod := Color(k_bright, k_bright, k_bright)
			for p in _led_panels:
				var mat_ad: StandardMaterial3D = p["mat_ad"] as StandardMaterial3D
				mat_ad.albedo_color = c_mod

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
			var cw: float = float(cf.get("wait", 0.0))
			if cw > 0.0:
				cf["wait"] = cw - delta
				if cw - delta <= 0.0:
					nd.visible = true
				keep_c.append(cf)
				continue
			var vel: Vector3 = cf["vel"]
			vel.y -= float(cf.get("g", 9.5)) * delta
			cf["vel"] = vel
			nd.position += vel * delta
			nd.rotation += (cf["rv"] as Vector3) * delta
			if cf.has("grow"):
				nd.scale += (cf["grow"] as Vector3) * delta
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
				var ph: float = float(p["phase"])
				var t_c: float = 2.35 - _goal_pause
				if _cele_kind == 1:
					# Salto: tiap pemain berputar ke belakang satu kali per lompatan
					var u: float = fposmod(t_c * 1.15 + ph * 0.06, 1.0)
					nd.position.y = sin(u * PI) * 1.9
					nd.rotation.x = -u * TAU
					nd.rotation.z = 0.0
				elif _cele_kind == 2:
					# Goyang: hentakan kecil + miring kiri-kanan sambil berputar pelan
					nd.position.y = absf(sin(_match_t * 12.0 + ph)) * 0.35
					nd.rotation.x = 0.0
					nd.rotation.y += 2.2 * delta
					nd.rotation.z = sin(_match_t * 7.0 + ph) * 0.55
				elif _cele_kind == 3:
					# Gelombang: lompat bergiliran seperti ombak
					nd.position.y = maxf(0.0, sin(_match_t * 7.0 - ph * 2.0)) * 1.5
					nd.rotation.x = 0.0
					nd.rotation.z = 0.0
				elif _cele_kind == 4:
					# Badai Petir: lompatan penuh energi + putaran cepat
					nd.position.y = absf(sin(_match_t * 14.0 + ph)) * 1.75
					nd.rotation.x = 0.0
					nd.rotation.y += 9.5 * delta
					nd.rotation.z = sin(_match_t * 22.0 + ph) * 0.24
				else:
					var jp: float = absf(sin(_match_t * 9.5 + ph)) * 1.15
					nd.position.y = jp
					nd.rotation.x = 0.0
					nd.rotation.y += 5.5 * delta
					nd.rotation.z = sin(_match_t * 9.5 + ph) * 0.16
			else:
				nd.position.y = 0.0
				nd.rotation.x = 0.0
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
				nd2.rotation.x = 0.0
				nd2.rotation.z = 0.0
			_goal_team = -1
			_reset_kickoff()
		return

	if _halftime_pause > 0.0:
		_halftime_pause -= delta
		_cam.position = _cam.position.lerp(Vector3(0.0, 27.5, 29.0), minf(1.0, 4.0 * delta))
		_cam.look_at(Vector3.ZERO, Vector3.UP)
		_update_hud()
		if _halftime_pause <= 0.0:
			_time_left = HALF_SECONDS
			_reset_kickoff()
			_show_banner("BABAK 2 DIMULAI! (TUKAR SISI & KIPER)", 2.6)
		return

	_time_left = maxf(0.0, _time_left - delta)
	if _time_left <= 0.0:
		if _half == 1:
			_half = 2
			_halftime_pause = 2.6
			_ball_carrier = -1
			_ball_vel = Vector3.ZERO
			_play_sfx("victory", 0.4)
			_show_banner("BABAK 1 SELESAI (%d - %d) · TUKAR SISI & KIPER!" % [_score_a, _score_b], 2.6)
			_update_hud()
			return
		_finish_match()
		return

	# Input Gerak User (Joystick Analog Halus + Keyboard — bebas bug cursor sentuh di HP!)
	var move_in: Vector2 = _touch_pad.joystick_vector if _touch_pad != null else Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_in.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_in.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_in.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_in.x += 1.0
	var raw_len: float = move_in.length()
	if raw_len < 0.08:
		move_in = Vector2.ZERO
	else:
		var mag: float = clampf((raw_len - 0.08) / 0.92, 0.0, 1.0)
		move_in = move_in.normalized() * pow(mag, 1.15)
	_last_move_in = move_in
	if move_in.length() > 0.08:
		var target_aim: float = move_in.angle()
		_aim_dir = Vector2.from_angle(lerp_angle(_aim_dir.angle(), target_aim, minf(1.0, 20.0 * delta)))

	_auto_switch_cd = maxf(0.0, _auto_switch_cd - delta)
	_steal_cd = maxf(0.0, _steal_cd - delta)
	if _shoot_charging:
		_shoot_charge = minf(_shoot_charge + delta, SHOOT_FULL_T)
	_update_action_glow()
	_last_pass_t = maxf(0.0, _last_pass_t - delta)
	if _last_pass_t <= 0.0:
		_last_pass_target = -1
	_auto_switch_closest_to_ball()

	# Keyboard Ganti Pemain (TAB atau Q) & Gocek/Dash (SHIFT)
	var sw_down: bool = Input.is_key_pressed(KEY_TAB) or Input.is_key_pressed(KEY_Q)
	if sw_down and not _switch_key_held:
		_switch_to_best_teammate()
	_switch_key_held = sw_down

	var ally_spd: float = 9.9
	var enemy_spd: float = (7.8 if difficulty == "easy" else (10.3 if difficulty == "hard" else 9.2)) + float(cup_round - 1) * 0.35
	var b_xz := Vector3(_ball_pos.x, 0.0, _ball_pos.z)
	var b_vel_xz := Vector3(_ball_vel.x, 0.0, _ball_vel.z)
	var pred_ball: Vector3 = _pred_ball_xz(0.32)

	var press_a: Array = _pick_team_pressers(0, pred_ball)
	var press_b: Array = _pick_team_pressers(1, pred_ball)
	var init_a: bool = _team_has_initiative(0, b_xz)
	var init_b: bool = not init_a

	for idx in range(_players.size()):
		var p: Dictionary = _players[idx]
		p["dash_cd"] = maxf(0.0, float(p["dash_cd"]) - delta)
		p["dash_t"] = maxf(0.0, float(p["dash_t"]) - delta)
		p["evade_t"] = maxf(0.0, float(p["evade_t"]) - delta)
		p["kick_cd"] = maxf(0.0, float(p["kick_cd"]) - delta)
		p["touch_cd"] = maxf(0.0, float(p["touch_cd"]) - delta)
		p["tackle_cd"] = maxf(0.0, float(p["tackle_cd"]) - delta)
		p["tackle_t"] = maxf(0.0, float(p["tackle_t"]) - delta)
		var pos: Vector3 = p["pos"]
		var cur_vel: Vector3 = p["vel"]
		var desired_vel := Vector3.ZERO
		var team: int = int(p["team"])
		var atk_dir: float = _team_atk_dir(team)
		var enemy_goal_x: float = HALF_X * atk_dir
		var own_goal_x: float = -HALF_X * atk_dir
		var is_carrier: bool = (_ball_carrier == idx)
		var in_dash: bool = (float(p["dash_t"]) > 0.0)

		if bool(p["is_player"]):
			if in_dash:
				var dd: Vector3 = p["dash_dir"]
				desired_vel = dd * (15.2 if is_carrier else 14.2)
			else:
				var u_spd: float = 9.2 if is_carrier else 9.8
				desired_vel = Vector3(move_in.x, 0.0, move_in.y) * u_spd
			var space_down: bool = Input.is_key_pressed(KEY_SPACE)
			if space_down and not _space_held and float(p["kick_cd"]) <= 0.0 and _is_user_ball_nearby(p):
				_shoot_charging = true
				_shoot_charge = 0.0
			elif not space_down and _space_held:
				_end_shoot_charge()
			_space_held = space_down
			if Input.is_key_pressed(KEY_E) and float(p["kick_cd"]) <= 0.0:
				if _is_user_ball_nearby(p):
					_do_pass(p)
			if Input.is_key_pressed(KEY_R) and float(p["kick_cd"]) <= 0.0 and _is_user_ball_nearby(p):
				_do_through_ball(p)
			if Input.is_key_pressed(KEY_F):
				_do_tackle(p)
		elif in_dash:
			var dd_ai: Vector3 = p["dash_dir"]
			desired_vel = dd_ai * (13.6 if is_carrier else 13.0)
		elif is_carrier:
			var spd_c: float = ally_spd if team == 0 else enemy_spd
			desired_vel = _update_ai_carrier(idx, p, spd_c, delta)
		else:
			var role: String = String(p["role"])
			var spd: float = ally_spd if team == 0 else enemy_spd
			var primary: Dictionary = press_a[0] if team == 0 else press_b[0]
			var secondary: Dictionary = press_a[1] if team == 0 else press_b[1]
			var has_init: bool = init_a if team == 0 else init_b
			var is_primary: bool = (p == primary)
			var is_secondary: bool = (p == secondary)
			var phase: float = float(p["phase"])
			var weave_z: float = sin(_match_t * 1.65 + phase) * 2.8
			var weave_x: float = cos(_match_t * 1.35 + phase * 1.3) * 2.2
			var target: Vector3 = pos

			if role == "gk":
				# Kiper cerdas: prediksi titik potong tembakan cepat, atau maju sigap bila bola lepas di kotak penalti
				var goal_line_x: float = own_goal_x + atk_dir * 2.6
				var shot_toward_me: bool = (b_vel_xz.x * (-atk_dir) > 8.0) and (_ball_carrier == -1)
				var in_box: bool = absf(pred_ball.x - own_goal_x) < 10.5 and absf(pred_ball.z) < 9.6
				if shot_toward_me:
					var t_hit: float = clampf((goal_line_x - _ball_pos.x) / _ball_vel.x, 0.0, 1.4)
					var pred_z: float = clampf(_ball_pos.z + _ball_vel.z * t_hit, -GOAL_HALF_Z + 0.5, GOAL_HALF_Z - 0.5)
					target = Vector3(goal_line_x, 0.0, pred_z)
					spd *= 1.24
				elif in_box and _ball_carrier == -1 and (b_vel_xz.length() < 14.0 or pos.distance_to(b_xz) < 6.0):
					target = pred_ball
					spd *= 1.08
				else:
					var adv_x: float = own_goal_x + atk_dir * (2.6 + clampf((18.0 - absf(b_xz.x - own_goal_x)) * 0.14, 0.0, 2.2))
					var track_z: float = clampf(pred_ball.z * 0.72, -GOAL_HALF_Z + 0.85, GOAL_HALF_Z - 0.85)
					target = Vector3(adv_x, 0.0, track_z)
			elif is_primary:
				# Presser utama: tekan sisi gawang pembawa bola lawan (goal-side contain) + lunge tekel saat dekat
				if _ball_carrier >= 0 and int(_players[_ball_carrier]["team"]) != team:
					var car_p: Vector3 = _players[_ball_carrier]["pos"]
					target = car_p + Vector3(-atk_dir * 0.85, 0.0, 0.0)
					if pos.distance_to(b_xz) < 3.1 and float(p["dash_cd"]) <= 0.0 and difficulty != "easy":
						var ldir := (b_xz - pos)
						ldir.y = 0.0
						if ldir.length_squared() > 0.01:
							p["dash_dir"] = ldir.normalized()
							p["dash_t"] = 0.16
							p["dash_cd"] = 2.4
				else:
					target = pred_ball
				spd *= 1.07
			else:
				var tac_bias: float = 0.0
				if team == 0:
					if _squad_order == "attack":
						tac_bias = 9.5
					elif _squad_order == "defend":
						tac_bias = -11.5

				if is_secondary and not has_init:
					# Tekanan sekunder: jaga lawan berbahaya di sisi gawang & potong jalur operan
					var opp: Dictionary = _find_dangerous_opponent(team, b_xz, true)
					if not opp.is_empty():
						var opp_p: Vector3 = opp["pos"]
						var goal_pt := Vector3(own_goal_x, 0.0, 0.0)
						target = opp_p.lerp(goal_pt, 0.30).lerp(pred_ball, 0.22)
					else:
						target = pred_ball.lerp(Vector3(own_goal_x, 0.0, 0.0), 0.38)
				else:
					# Formasi taktis 5v5: buka ruang lebar, tusuk tiang jauh, & jaga jarak antar rekan
					var atk_push: float = (8.8 if has_init else -4.2) + tac_bias
					if role == "flank_l":
						var base_z: float = -5.6 if b_xz.z > 3.5 else -12.6
						target = Vector3(
							clampf(pred_ball.x + atk_dir * (atk_push + 1.8) + weave_x, -HALF_X + 5.5, HALF_X - 3.5),
							0.0,
							clampf(base_z + weave_z * 0.65, -HALF_Z + 2.2, -2.0)
						)
					elif role == "flank_r":
						var base_z_r: float = 5.6 if b_xz.z < -3.5 else 12.6
						target = Vector3(
							clampf(pred_ball.x + atk_dir * (atk_push + 1.8) + weave_x, -HALF_X + 5.5, HALF_X - 3.5),
							0.0,
							clampf(base_z_r + weave_z * 0.65, 2.0, HALF_Z - 2.2)
						)
					elif role == "anchor":
						var mid_x: float = lerpf(own_goal_x + atk_dir * 8.5, pred_ball.x - atk_dir * 6.5, 0.60 if has_init else 0.40)
						target = Vector3(
							clampf(mid_x + tac_bias * 0.55 + weave_x * 0.35, -HALF_X + 6.0, HALF_X - 7.5),
							0.0,
							clampf(pred_ball.z * 0.52 + weave_z * 0.40, -8.5, 8.5)
						)
					else:
						var pocket_z: float = clampf(-pred_ball.z * 0.45 + weave_z, -9.5, 9.5)
						target = Vector3(
							clampf(pred_ball.x + atk_dir * (atk_push + 3.8) + weave_x, -HALF_X + 6.0, HALF_X - 3.2),
							0.0,
							pocket_z
						)

				# Repulsi halus dari rekan satu tim (< 6m) agar tim selalu tersebar rapi dan tidak bergerombol!
				for mate_i in range(_players.size()):
					if mate_i == idx:
						continue
					var mt: Dictionary = _players[mate_i]
					if int(mt["team"]) != team or String(mt["role"]) == "gk":
						continue
					var sep: Vector3 = pos - (mt["pos"] as Vector3)
					sep.y = 0.0
					var sd: float = sep.length()
					if sd > 0.1 and sd < 6.0:
						target += sep.normalized() * (6.0 - sd) * 0.65

			var to_t: Vector3 = target - pos
			to_t.y = 0.0
			var dist_t: float = to_t.length()
			if dist_t > 0.42:
				var ramp: float = clampf(dist_t / 2.0, 0.35, 1.0)
				desired_vel = to_t.normalized() * spd * ramp

		# Akselerasi & deselerasi responsif + smooth yaw & body lean saat gocek/berbelok
		var accel: float = 26.0 if in_dash else ((18.5 if desired_vel.length_squared() > 0.1 else 14.0) if bool(p["is_player"]) else 11.5)
		cur_vel = cur_vel.lerp(desired_vel, minf(1.0, accel * delta))
		pos += cur_vel * delta
		pos.x = clampf(pos.x, -HALF_X + 1.0, HALF_X - 1.0)
		pos.z = clampf(pos.z, -HALF_Z + 1.0, HALF_Z - 1.0)
		var old_yaw: float = float(p["yaw"])
		if cur_vel.length_squared() > 0.12:
			var target_yaw: float = atan2(cur_vel.x, cur_vel.z)
			p["yaw"] = lerp_angle(old_yaw, target_yaw, minf(1.0, 16.5 * delta))
		var yaw_diff: float = wrapf(float(p["yaw"]) - old_yaw, -PI, PI)
		var tgt_lean: float = clampf(-yaw_diff * 5.2, -0.26, 0.26)
		p["lean"] = lerpf(float(p["lean"]), tgt_lean, minf(1.0, 12.0 * delta))
		p["vel"] = cur_vel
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

	# Sinkronkan visual pemain (posisi, rotasi, lean & bob lari halus)
	for idx in range(_players.size()):
		var p: Dictionary = _players[idx]
		var pos: Vector3 = p["pos"]
		var spd_l: float = (p["vel"] as Vector3).length()
		var nd: Node3D = p["node"]
		var bob_y: float = absf(sin(_match_t * 11.0 + float(p["phase"]))) * clampf(spd_l / 12.0, 0.0, 1.0) * 0.14
		nd.position = Vector3(pos.x, bob_y, pos.z)
		nd.rotation.y = float(p["yaw"])
		nd.rotation.z = float(p["lean"])

	# Dribble Magnetis Smooth, Perebutan Bola (Steal/Tackle), & Tangkapan Bola Bebas
	if _ball_carrier >= 0 and _ball_carrier < _players.size():
		var car: Dictionary = _players[_ball_carrier]
		var c_pos: Vector3 = car["pos"]
		var c_vel: Vector3 = car["vel"]
		var c_yaw: float = float(car["yaw"])
		var fwd := Vector3(sin(c_yaw), 0.0, cos(c_yaw))
		if c_vel.length_squared() > 2.5:
			fwd = fwd.lerp(Vector3(c_vel.x, 0.0, c_vel.z).normalized(), 0.55).normalized()
		var dribble_dist: float = 1.38 if float(car["dash_t"]) > 0.0 else 1.20
		var tgt_b := Vector3(
			clampf(c_pos.x + fwd.x * dribble_dist, -HALF_X + BALL_RADIUS, HALF_X - BALL_RADIUS),
			BALL_RADIUS,
			clampf(c_pos.z + fwd.z * dribble_dist, -HALF_Z + BALL_RADIUS, HALF_Z - BALL_RADIUS)
		)
		_ball_pos = _ball_pos.lerp(tgt_b, minf(1.0, 22.0 * delta))
		_ball_vel = Vector3(c_vel.x, 0.0, c_vel.z)

		# Cek perebutan bola oleh lawan (hanya jika tidak sedang kebal gocek evade_t & _steal_cd selesai)
		if _steal_cd <= 0.0 and float(car["evade_t"]) <= 0.0:
			var c_team: int = int(car["team"])
			var b2c := Vector2(_ball_pos.x, _ball_pos.z)
			for oi in range(_players.size()):
				var op: Dictionary = _players[oi]
				if int(op["team"]) == c_team or float(op["touch_cd"]) > 0.0:
					continue
				var reach: float = 2.08 if float(op["dash_t"]) > 0.0 else 1.72
				if float(op["tackle_t"]) > 0.0:
					reach = 2.9   # tombol REBUT: jangkauan tekel diperlebar singkat
				var op2 := Vector2((op["pos"] as Vector3).x, (op["pos"] as Vector3).z)
				if op2.distance_to(b2c) < reach:
					car["touch_cd"] = 0.56
					_ball_carrier = oi
					_steal_cd = 0.36
					op["ai_dec_t"] = 0.22 if not bool(op["is_player"]) else 0.0
					if int(op["team"]) == 0 and String(op["role"]) != "gk" and oi != _active_player_idx:
						_auto_switch_cd = 0.45
						_set_active_player(oi, false)
					_play_sfx("switch", -2.0)
					break
	else:
		# Bola bebas: pemain yang menjangkau bola langsung mengontrol/menangkapnya dengan halus
		var b2f := Vector2(_ball_pos.x, _ball_pos.z)
		for idx in range(_players.size()):
			var p: Dictionary = _players[idx]
			if float(p["touch_cd"]) > 0.0:
				continue
			var is_gk: bool = (String(p["role"]) == "gk")
			var max_y: float = 3.4 if is_gk else 2.35
			if _ball_pos.y > max_y:
				continue
			var p2 := Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z)
			var grab_r: float = BALL_RADIUS + (1.28 if is_gk else 0.88)
			if float(p["tackle_t"]) > 0.0:
				grab_r += 0.9   # REBUT juga memperluas jangkauan ambil bola lepas
			if p2.distance_to(b2f) < grab_r:
				# Kiper menepis bola super keras ke sisi aman, atau menangkap bola terkendali
				var atk_dir_gk: float = _team_atk_dir(int(p["team"]))
				if is_gk and _ball_vel.length() > 18.0 and _ball_vel.x * (-atk_dir_gk) > 10.0:
					var parry_dir := Vector2(atk_dir_gk * 0.85, (1.0 if _ball_pos.z >= 0.0 else -1.0) * 0.52).normalized()
					_launch_ball(parry_dir, 16.0, 3.6)
					p["touch_cd"] = 0.40
					_play_sfx("build", -1.5)
					break
				_ball_carrier = idx
				_steal_cd = 0.28
				p["ai_dec_t"] = 0.44 if is_gk else (0.22 if not bool(p["is_player"]) else 0.0)
				if int(p["team"]) == 0 and not is_gk and idx != _active_player_idx:
					_auto_switch_cd = 0.45
					_set_active_player(idx, false)
				_play_sfx("switch", -3.0)
				break

	# Fisika bola 3D (hanya melayang/menggelinding bebas saat tidak sedang di-dribble)
	if _ball_carrier < 0:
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

		var drag: float = pow(0.64, delta) if _ball_pos.y <= BALL_RADIUS + 0.08 else pow(0.88, delta)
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
					var team0_scored: bool = (_ball_pos.x * _team_atk_dir(0) > 0.0)
					if team0_scored:
						_score_a += 1
						_goal_team = 0
						_show_banner("GOOOAL!! TIM KAMU MENCETAK GOL! (%d - %d)" % [_score_a, _score_b], 2.4)
						_play_sfx("victory", 0.6)
					else:
						_score_b += 1
						_goal_team = 1
						_show_banner("LAWAN MENCETAK GOL! (%d - %d)" % [_score_a, _score_b], 2.2)
						_play_sfx("explosion", 0.3)
					_spawn_goal_celebration(Vector3((HALF_X + 1.4) * (1.0 if _ball_pos.x > 0.0 else -1.0), 1.6, _ball_pos.z))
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
	VictoryShowcase.hide_hud_except(_end_overlay)
	if won:
		_end_overlay.anchor_top = 0.58
		VictoryShowcase.launch(self, Color(0.14, 0.56, 1.0), Color(1.0, 0.84, 0.18), 4)
	_end_overlay.visible = true

# =========================================================================
# PAPAN SKOR ATAS AAA CYBER-ESPORTS HEXAGON HUD
# =========================================================================
class HexScoreboardHud extends Control:
	var col_a: Color = Color(0.16, 0.78, 1.0)
	var col_b: Color = Color(1.0, 0.32, 0.34)
	var score_a: int = 0
	var score_b: int = 0
	var timer_txt: String = "02:30"
	var half_txt: String = "BABAK 1 / 2"
	var round_txt: String = "FUTSAL 5v5"

	func _init(ca: Color, cb: Color) -> void:
		col_a = ca
		col_b = cb
		custom_minimum_size = Vector2(528, 76)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_data(sa: int, sb: int, t_txt: String, h_txt: String, r_txt: String) -> void:
		if score_a == sa and score_b == sb and timer_txt == t_txt and half_txt == h_txt and round_txt == r_txt:
			return
		score_a = sa
		score_b = sb
		timer_txt = t_txt
		half_txt = h_txt
		round_txt = r_txt
		queue_redraw()

	func _hex_box(cx: float, cy: float, hw: float, hh: float, tip: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(cx - hw, cy),
			Vector2(cx - hw + tip, cy - hh),
			Vector2(cx + hw - tip, cy - hh),
			Vector2(cx + hw, cy),
			Vector2(cx + hw - tip, cy + hh),
			Vector2(cx - hw + tip, cy + hh),
		])

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 120.0 or h < 36.0:
			return
		var cx: float = w * 0.5
		var gold := Color(1.0, 0.80, 0.18)
		var cyan := Color(0.16, 0.88, 1.0)
		var font: Font = ThemeDB.fallback_font

		# 1. Rangka utama trapezoid-hexagon cyber gelap
		var wing_y0: float = 10.0
		var wing_y1: float = h - 10.0
		var chassis := PackedVector2Array([
			Vector2(22.0, wing_y0),
			Vector2(w - 22.0, wing_y0),
			Vector2(w - 4.0, h * 0.5),
			Vector2(w - 26.0, wing_y1),
			Vector2(26.0, wing_y1),
			Vector2(4.0, h * 0.5),
		])
		draw_colored_polygon(chassis, Color(0.022, 0.052, 0.13, 0.94))

		# Pendaran sayap tim kiri & kanan
		var left_glow := PackedVector2Array([
			Vector2(22.0, wing_y0),
			Vector2(cx - 82.0, wing_y0),
			Vector2(cx - 94.0, wing_y1),
			Vector2(26.0, wing_y1),
			Vector2(4.0, h * 0.5),
		])
		draw_colored_polygon(left_glow, Color(col_a.r, col_a.g, col_a.b, 0.16))
		var right_glow := PackedVector2Array([
			Vector2(cx + 82.0, wing_y0),
			Vector2(w - 22.0, wing_y0),
			Vector2(w - 4.0, h * 0.5),
			Vector2(w - 26.0, wing_y1),
			Vector2(cx + 94.0, wing_y1),
		])
		draw_colored_polygon(right_glow, Color(col_b.r, col_b.g, col_b.b, 0.16))

		# Garis vent diagonal cyber di kiri & kanan luar
		for vi in range(3):
			var lx: float = 28.0 + float(vi) * 8.0
			draw_line(Vector2(lx, wing_y0 + 7.0), Vector2(lx - 6.0, wing_y0 + 17.0), Color(col_a.r, col_a.g, col_a.b, 0.55), 2.0, true)
			var rx: float = w - 28.0 - float(vi) * 8.0
			draw_line(Vector2(rx, wing_y0 + 7.0), Vector2(rx + 6.0, wing_y0 + 17.0), Color(col_b.r, col_b.g, col_b.b, 0.55), 2.0, true)

		# Rim neon rangka utama (kiri warna tim A, kanan warna tim B)
		var cloop := chassis.duplicate()
		cloop.append(chassis[0])
		draw_polyline(cloop, Color(cyan.r, cyan.g, cyan.b, 0.28), 6.0, true)
		draw_line(chassis[5], chassis[0], col_a.lightened(0.32), 2.4, true)
		draw_line(chassis[0], Vector2(cx, wing_y0), col_a.lightened(0.28), 2.2, true)
		draw_line(Vector2(cx, wing_y0), chassis[1], col_b.lightened(0.28), 2.2, true)
		draw_line(chassis[1], chassis[2], col_b.lightened(0.32), 2.4, true)
		draw_line(chassis[2], chassis[3], col_b.lightened(0.24), 2.2, true)
		draw_line(chassis[3], Vector2(cx, wing_y1), col_b.lightened(0.20), 2.0, true)
		draw_line(Vector2(cx, wing_y1), chassis[4], col_a.lightened(0.20), 2.0, true)
		draw_line(chassis[4], chassis[5], col_a.lightened(0.24), 2.2, true)

		# 2. Pod Skor Heksagon Kiri (KAMU) & Kanan (LAWAN)
		var sc_l_cx: float = cx - 122.0
		var sc_r_cx: float = cx + 122.0
		var sc_cy: float = h * 0.5
		var hex_l := _hex_box(sc_l_cx, sc_cy, 36.0, 22.0, 11.0)
		var hex_r := _hex_box(sc_r_cx, sc_cy, 36.0, 22.0, 11.0)
		var hl_loop := hex_l.duplicate(); hl_loop.append(hex_l[0])
		var hr_loop := hex_r.duplicate(); hr_loop.append(hex_r[0])

		draw_colored_polygon(hex_l, col_a.darkened(0.55))
		draw_polyline(hl_loop, Color(col_a.r, col_a.g, col_a.b, 0.45), 5.0, true)
		draw_polyline(hl_loop, col_a.lightened(0.38), 2.2, true)

		draw_colored_polygon(hex_r, col_b.darkened(0.55))
		draw_polyline(hr_loop, Color(col_b.r, col_b.g, col_b.b, 0.45), 5.0, true)
		draw_polyline(hr_loop, col_b.lightened(0.38), 2.2, true)

		# 3. Core Heksagon Tengah (BABAK + TIMER + FORMAT) berbingkai emas
		var core := PackedVector2Array([
			Vector2(cx - 78.0, 4.0),
			Vector2(cx + 78.0, 4.0),
			Vector2(cx + 90.0, h * 0.5),
			Vector2(cx + 74.0, h - 4.0),
			Vector2(cx - 74.0, h - 4.0),
			Vector2(cx - 90.0, h * 0.5),
		])
		var core_loop := core.duplicate(); core_loop.append(core[0])
		draw_colored_polygon(core, Color(0.032, 0.068, 0.165, 0.98))
		draw_polyline(core_loop, Color(gold.r, gold.g, gold.b, 0.36), 6.0, true)
		draw_polyline(core_loop, gold, 2.3, true)
		draw_line(Vector2(cx - 48.0, 6.0), Vector2(cx + 48.0, 6.0), Color(1.0, 0.95, 0.65), 2.2, true)

		# 4. Teks Label Tim, Skor, Babak, & Waktu (dengan bayangan gelap agar kontras 100%)
		var sh := Color(0.02, 0.04, 0.10, 0.95)
		# Label KAMU (kiri luar)
		draw_string(font, Vector2(20.0, sc_cy + 5.0) + Vector2(1.5, 1.5), "KAMU", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 14, sh)
		draw_string(font, Vector2(20.0, sc_cy + 5.0), "KAMU", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 14, col_a.lightened(0.45))
		# Label LAWAN (kanan luar)
		draw_string(font, Vector2(w - 112.0, sc_cy + 5.0) + Vector2(1.5, 1.5), "LAWAN", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 14, sh)
		draw_string(font, Vector2(w - 112.0, sc_cy + 5.0), "LAWAN", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 14, col_b.lightened(0.45))

		# Angka Skor Kiri & Kanan
		var sa_s: String = "%02d" % score_a
		var sb_s: String = "%02d" % score_b
		draw_string(font, Vector2(sc_l_cx - 34.0, sc_cy + 9.0) + Vector2(1.5, 1.8), sa_s, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 26, sh)
		draw_string(font, Vector2(sc_l_cx - 34.0, sc_cy + 9.0), sa_s, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 26, Color(1.0, 0.96, 0.72))
		draw_string(font, Vector2(sc_r_cx - 34.0, sc_cy + 9.0) + Vector2(1.5, 1.8), sb_s, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 26, sh)
		draw_string(font, Vector2(sc_r_cx - 34.0, sc_cy + 9.0), sb_s, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 26, Color(1.0, 0.96, 0.72))

		# Tengah: BABAK 1/2 (atas) + TIMER (tengah) + ROUND (bawah)
		draw_string(font, Vector2(cx - 70.0, 21.0) + Vector2(1.0, 1.2), half_txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, sh)
		draw_string(font, Vector2(cx - 70.0, 21.0), half_txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, gold)
		draw_string(font, Vector2(cx - 70.0, 47.0) + Vector2(1.5, 1.8), timer_txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 24, sh)
		draw_string(font, Vector2(cx - 70.0, 47.0), timer_txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 24, Color(0.98, 0.99, 1.0))
		draw_string(font, Vector2(cx - 70.0, 64.0) + Vector2(1.0, 1.0), round_txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 10, sh)
		draw_string(font, Vector2(cx - 70.0, 64.0), round_txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 10, cyan.lightened(0.25))


func _update_hud() -> void:
	var mins: int = int(_time_left) / 60
	var secs: int = int(_time_left) % 60
	var t_txt: String = "%02d:%02d" % [mins, secs]
	var h_txt: String = "BABAK %d / 2" % _half
	var r_txt: String = String(ROUND_NAMES[cup_round]) if is_tournament else "FUTSAL 5v5"
	if _score_hud != null:
		_score_hud.set_data(_score_a, _score_b, t_txt, h_txt, r_txt)

func _make_box(bg: Color, r: int, border: Color = Color(0.05, 0.08, 0.14), bw: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_detail = 1
	sb.set_corner_radius_all(mini(r, 12))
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

	# Papan Skor AAA Cyber-Esports Hexagon HUD di Tengah Atas
	var pal_a: Dictionary = TeamColors.palette(player_color_idx)
	var pal_b: Dictionary = TeamColors.palette(enemy_color_idx)
	_score_hud = HexScoreboardHud.new(pal_a["main"], pal_b["main"])
	_score_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_score_hud.offset_left = -264
	_score_hud.offset_right = 264
	_score_hud.offset_top = 8
	_score_hud.offset_bottom = 84
	root.add_child(_score_hud)

	var exit_btn := LobbyKit.hex_btn("◀ LOBI", Color(0.18, 0.72, 0.96), 15, Vector2(122, 44))
	exit_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_btn.offset_left = -138
	exit_btn.offset_right = -16
	exit_btn.offset_top = 14
	exit_btn.offset_bottom = 58
	exit_btn.pressed.connect(func(): exit_requested.emit())
	root.add_child(exit_btn)

	_banner_lbl = _hud_lbl("", 28, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -360
	_banner_lbl.offset_right = 360
	_banner_lbl.offset_top = 92
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	# Kontrol Sentuh Multi-Touch seragam gaya Deathmatch + tombol GANTI pemain
	_touch_pad = UnifiedTouchPad.new()
	root.add_child(_touch_pad)
	_touch_pad.setup_buttons([
		{"id": "shoot",  "icon": "kick",   "label": "TEMBAK",  "col": Color(0.96, 0.30, 0.20), "r": 58.0, "off": Vector2(-112.0, -116.0)},
		{"id": "pass",   "icon": "pass",   "label": "",        "col": Color(0.96, 0.74, 0.14), "r": 52.0, "off": Vector2(-250.0, -104.0)},
		{"id": "switch", "icon": "switch", "label": "",        "col": Color(0.62, 0.32, 0.96), "r": 48.0, "off": Vector2(-150.0, -250.0)},
	], true)
	_touch_pad.button_pressed.connect(func(btn_id: String):
		var p: Dictionary = _get_active_player()
		if p.is_empty():
			return
		if btn_id == "shoot":
			# Tahan = isi tenaga, lepas = tendangan ke gawang (lihat _end_shoot_charge)
			if float(p["kick_cd"]) <= 0.0 and _is_user_ball_nearby(p):
				_shoot_charging = true
				_shoot_charge = 0.0
		elif btn_id == "switch":
			# Tombol dinamis: pegang bola -> UMPAN TEROBOSAN; tanpa bola -> GANTI pemain
			if _is_user_ball_nearby(p):
				if float(p["kick_cd"]) <= 0.0:
					_do_through_ball(p)
			else:
				_switch_to_best_teammate()
		elif btn_id == "pass":
			# Tombol dinamis: pegang bola -> OPER ke rekan; tanpa bola -> REBUT / bertahan
			if _is_user_ball_nearby(p):
				if float(p["kick_cd"]) <= 0.0:
					_do_pass(p)
			else:
				_do_tackle(p)
	)
	_touch_pad.button_released.connect(func(btn_id: String):
		if btn_id == "shoot":
			_end_shoot_charge()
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
		_half = 1
		_halftime_pause = 0.0
		_time_left = HALF_SECONDS
		VictoryShowcase.clear_all(self)
		VictoryShowcase.restore_hud_except(_end_overlay)
		if _cam != null:
			_cam.current = true
		_match_over = false
		_end_overlay.visible = false
		_reset_kickoff()
		_show_banner("%s · BABAK 1 — KICK OFF!" % String(ROUND_NAMES[cup_round]))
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
