extends Node3D
const UiTheme = preload("res://scripts/UiTheme.gd")
# StreetRunMode.gd — Mode Street Runner (F6 / R8 / S11) untuk Cup Racing.
# - Jalan 3 jalur tak berujung di-stream per chunk (±60 m: lurus, jembatan neon, terowongan, ramp lompatan)
#   dan otomatis di-free di belakang pemain agar memori & FPS tetap stabil.
# - Lalu lintas searah & berlawanan arah, rintangan barikade/drum, koin emas, pickup nitro, near-miss combo.
# - Memakai visual KartRacer (kelas mobil, warna livery, & aksesori 3D pilihan pemain).
# - Rekor lokal disimpan di user://street_run.json + laporan XP/VP ke RankingClient.

const KartRacerScript = preload("res://modes/racing/KartRacer.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const UnifiedTouchPad = preload("res://scripts/UnifiedTouchPad.gd")

signal exit_requested
signal restart_requested

const SAVE_PATH: String = "user://street_run.json"
const CHUNK_LEN: float = 60.0
const CHUNKS_AHEAD: int = 7
const LANE_X: Array = [-4.2, 0.0, 4.2]
const ROAD_HALF_W: float = 6.8

const THEME_PALETTES: Dictionary = {
	"island": {"ground": Color(0.18, 0.48, 0.24), "road": Color(0.16, 0.18, 0.22), "accent": Color(0.14, 0.90, 1.0), "side": Color(0.18, 0.56, 0.24)},
	"canyon": {"ground": Color(0.58, 0.38, 0.24), "road": Color(0.20, 0.19, 0.22), "accent": Color(1.0, 0.62, 0.14), "side": Color(0.68, 0.44, 0.28)},
	"factory": {"ground": Color(0.20, 0.22, 0.28), "road": Color(0.14, 0.16, 0.20), "accent": Color(1.0, 0.78, 0.14), "side": Color(0.32, 0.36, 0.44)},
	"arctic": {"ground": Color(0.76, 0.86, 0.96), "road": Color(0.18, 0.22, 0.30), "accent": Color(0.24, 0.94, 1.0), "side": Color(0.64, 0.80, 0.96)},
}

var _map_key: String = "island"
var _difficulty: String = "normal"
var _player_color: int = 0
var _kart_class: String = "speedster"
var _kart_acc: String = "acc_none"
var _fx_high: bool = true
var _sfx_owner: Node = null

var _cam: Camera3D = null
var _player: Node3D = null
var _world_root: Node3D = null
var _chunks: Array = []          # [{node, z_start, z_end, kind}]
var _obstacles: Array = []       # [{node, kind, x, z, vz, near_done, active}]
var _pickups: Array = []         # [{node, kind, x, z, active}]
var _ramps: Array = []           # [{z, x, w}]
var _next_chunk_z: float = -30.0
var _chunk_idx: int = 0

var _px: float = 0.0
var _py: float = 0.0
var _pvy: float = 0.0
var _pz: float = 0.0
var _speed: float = 34.0
var _speed_mult: float = 1.0
var _turn_mult: float = 1.0
var _nos: float = 100.0
var _nos_locked: bool = false
var _hp: int = 3
var _invuln: float = 0.0
var _shake: float = 0.0

var _distance: float = 0.0
var _coins: int = 0
var _near_misses: int = 0
var _combo: int = 0
var _combo_t: float = 0.0
var _score: int = 0
var _best_score: int = 0
var _game_over: bool = false
var _started: bool = false
var _time_s: float = 0.0

var _rng := RandomNumberGenerator.new()
var _mat_road: StandardMaterial3D
var _mat_ground: StandardMaterial3D
var _mat_line: StandardMaterial3D
var _mat_accent: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_coin: StandardMaterial3D
var _mat_nitro: StandardMaterial3D
var _mat_hazard: StandardMaterial3D
var _mat_bridge: StandardMaterial3D
var _mat_tunnel: StandardMaterial3D
var _unit_box: BoxMesh
var _coin_cyl: CylinderMesh
var _nitro_cyl: CylinderMesh
var _traffic_mats: Array = []

var _hud_layer: CanvasLayer = null
var _touch_pad: Control = null
var _score_lbl: Label = null
var _dist_lbl: Label = null
var _spd_lbl: Label = null
var _hp_lbl: Label = null
var _combo_lbl: Label = null
var _over_box: CenterContainer = null
var _over_stats: Label = null


func start_mode(cfg: Dictionary) -> void:
	var opts: Dictionary = cfg.get("options", {}) as Dictionary
	_map_key = String(cfg.get("map", "island"))
	_difficulty = String(cfg.get("difficulty", "normal"))
	_player_color = int(cfg.get("player_color", 0))
	_sfx_owner = cfg.get("sfx_owner", null)
	_kart_class = String(opts.get("kart_class", "speedster"))
	if not KartRacerScript.CLASSES.has(_kart_class):
		_kart_class = "speedster"
	_kart_acc = String(opts.get("kart_accessory", "acc_none"))
	_fx_high = String(opts.get("fx", "high")) != "low"

	var cdef: Dictionary = KartRacerScript.CLASSES[_kart_class] as Dictionary
	_speed_mult = float(cdef.get("speed", 1.0))
	_turn_mult = float(cdef.get("turn", 1.0))
	_hp = 4 if _kart_class in ["heavy", "truck"] else 3

	_rng.randomize()
	_load_best_score()
	_init_materials()
	_build_sky_and_light()

	_world_root = Node3D.new()
	add_child(_world_root)

	_cam = Camera3D.new()
	_cam.fov = 60.0
	_cam.far = 420.0
	add_child(_cam)
	_cam.current = true
	_cam.position = Vector3(0.0, 4.8, -9.8)
	_cam.look_at(Vector3(0.0, 1.3, 18.0), Vector3.UP)

	_spawn_player()
	for _i in range(CHUNKS_AHEAD):
		_spawn_next_chunk()

	_build_hud()
	_started = true


func _load_best_score() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if parsed is Dictionary:
		_best_score = maxi(0, int((parsed as Dictionary).get("best_score", 0)))


func _save_best_score() -> void:
	if _score > _best_score:
		_best_score = _score
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"best_score": _best_score,
			"last_score": _score,
			"last_dist": int(_distance),
			"last_coins": _coins,
		}))
		f.close()


func _init_materials() -> void:
	var pal: Dictionary = THEME_PALETTES.get(_map_key, {"ground": Color(0.08, 0.09, 0.16), "road": Color(0.13, 0.15, 0.22), "accent": Color(0.14, 0.90, 1.0), "side": Color(0.45, 0.24, 0.85)})
	_mat_road = StandardMaterial3D.new()
	_mat_road.albedo_color = pal["road"]
	_mat_road.roughness = 0.65

	_mat_ground = StandardMaterial3D.new()
	_mat_ground.albedo_color = pal["ground"]
	_mat_ground.roughness = 0.9

	_mat_line = StandardMaterial3D.new()
	_mat_line.albedo_color = Color(0.95, 0.96, 1.0)
	_mat_line.emission_enabled = true
	_mat_line.emission = Color(0.85, 0.90, 1.0)
	_mat_line.emission_energy_multiplier = 0.6

	_mat_accent = StandardMaterial3D.new()
	_mat_accent.albedo_color = pal["accent"]
	_mat_accent.emission_enabled = true
	_mat_accent.emission = pal["accent"]
	_mat_accent.emission_energy_multiplier = 1.9

	_mat_dark = StandardMaterial3D.new()
	_mat_dark.albedo_color = Color(0.12, 0.14, 0.19)
	_mat_dark.metallic = 0.55
	_mat_dark.roughness = 0.4

	_mat_coin = StandardMaterial3D.new()
	_mat_coin.albedo_color = Color(1.0, 0.82, 0.16)
	_mat_coin.metallic = 0.85
	_mat_coin.roughness = 0.2
	_mat_coin.emission_enabled = true
	_mat_coin.emission = Color(1.0, 0.72, 0.10)
	_mat_coin.emission_energy_multiplier = 1.1

	_mat_nitro = StandardMaterial3D.new()
	_mat_nitro.albedo_color = Color(0.16, 0.88, 1.0)
	_mat_nitro.emission_enabled = true
	_mat_nitro.emission = Color(0.16, 0.88, 1.0)
	_mat_nitro.emission_energy_multiplier = 2.0

	_mat_hazard = StandardMaterial3D.new()
	_mat_hazard.albedo_color = Color(0.96, 0.24, 0.18)
	_mat_hazard.emission_enabled = true
	_mat_hazard.emission = Color(0.96, 0.20, 0.12)
	_mat_hazard.emission_energy_multiplier = 0.65

	_mat_bridge = StandardMaterial3D.new()
	_mat_bridge.albedo_color = Color(0.22, 0.26, 0.36)
	_mat_bridge.metallic = 0.45

	_mat_tunnel = StandardMaterial3D.new()
	_mat_tunnel.albedo_color = Color(0.08, 0.10, 0.16)
	_mat_tunnel.roughness = 0.5

	_unit_box = BoxMesh.new()
	_unit_box.size = Vector3.ONE

	_coin_cyl = CylinderMesh.new()
	_coin_cyl.top_radius = 0.52
	_coin_cyl.bottom_radius = 0.52
	_coin_cyl.height = 0.16
	_coin_cyl.radial_segments = 10

	_nitro_cyl = CylinderMesh.new()
	_nitro_cyl.top_radius = 0.36
	_nitro_cyl.bottom_radius = 0.36
	_nitro_cyl.height = 1.05
	_nitro_cyl.radial_segments = 10

	_traffic_mats.clear()
	for tc in [
		Color(0.92, 0.24, 0.24),
		Color(0.18, 0.62, 0.96),
		Color(0.96, 0.78, 0.16),
		Color(0.22, 0.84, 0.44),
		Color(0.74, 0.32, 0.94),
		Color(0.96, 0.48, 0.16),
	]:
		var tm := StandardMaterial3D.new()
		tm.albedo_color = tc
		tm.metallic = 0.35
		tm.roughness = 0.35
		_traffic_mats.append(tm)


func _build_sky_and_light() -> void:
	var skies: Dictionary = {
		"island": [Color(0.14, 0.42, 0.78), Color(0.54, 0.78, 0.96), Color(0.62, 0.80, 0.94)],
		"canyon": [Color(0.46, 0.22, 0.14), Color(0.92, 0.56, 0.28), Color(0.84, 0.54, 0.34)],
		"factory": [Color(0.08, 0.10, 0.18), Color(0.24, 0.28, 0.40), Color(0.18, 0.22, 0.32)],
		"arctic": [Color(0.12, 0.26, 0.52), Color(0.62, 0.80, 0.96), Color(0.72, 0.86, 0.98)],
	}
	var sk: Array = skies.get(_map_key, [Color(0.04, 0.05, 0.14), Color(0.18, 0.12, 0.36), Color(0.10, 0.10, 0.24)])
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sk[0]
	sky_mat.sky_horizon_color = sk[1]
	sky_mat.ground_bottom_color = (sk[0] as Color).darkened(0.55)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = sk[2]
	env.fog_density = 0.0022
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)


func _spawn_player() -> void:
	_player = Node3D.new()
	_player.set_script(KartRacerScript)
	_player.kart_class = _kart_class
	_player.kart_accessory = _kart_acc
	add_child(_player)
	_player.setup_racer(0, "KAMU", _player_color, true, 1.0, {"pos": Vector3.ZERO, "yaw": 0.0, "seg": 0})
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.position = Vector3(0.0, 0.14, 0.0)


func _mk_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_box
	mi.scale = sz
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _spawn_next_chunk() -> void:
	var z0: float = _next_chunk_z
	var zc: float = z0 + CHUNK_LEN * 0.5
	var cnode := Node3D.new()
	cnode.position = Vector3(0.0, 0.0, zc)
	_world_root.add_child(cnode)

	var kind: String = "straight"
	if _chunk_idx >= 3:
		var roll: int = _chunk_idx % 9
		if roll == 3:
			kind = "bridge"
		elif roll == 6:
			kind = "tunnel"
		elif roll == 8:
			kind = "ramp"

	# Permukaan jalan 3 jalur + tanah samping
	_mk_box(cnode, Vector3(ROAD_HALF_W * 2.0, 0.30, CHUNK_LEN), Vector3(0.0, -0.15, 0.0), _mat_road)
	if kind != "bridge":
		_mk_box(cnode, Vector3(92.0, 0.20, CHUNK_LEN), Vector3(0.0, -0.35, 0.0), _mat_ground)

	# Marka pemisah 3 jalur + pagar neon tepi
	for lx in [-2.1, 2.1]:
		for dz in [-22.0, -7.0, 8.0, 23.0]:
			_mk_box(cnode, Vector3(0.18, 0.03, 6.2), Vector3(lx, 0.02, dz), _mat_line)
	for sx in [-ROAD_HALF_W - 0.35, ROAD_HALF_W + 0.35]:
		_mk_box(cnode, Vector3(0.45, 0.85, CHUNK_LEN), Vector3(sx, 0.42, 0.0), _mat_dark)
		_mk_box(cnode, Vector3(0.16, 0.16, CHUNK_LEN), Vector3(sx * 0.96, 0.72, 0.0), _mat_accent)

	# Variasi struktur chunk: jembatan / terowongan / ramp
	if kind == "bridge":
		for dz in [-18.0, 0.0, 18.0]:
			for sx in [-ROAD_HALF_W - 0.8, ROAD_HALF_W + 0.8]:
				_mk_box(cnode, Vector3(0.9, 10.0, 1.4), Vector3(sx, -5.0, dz), _mat_bridge)
				_mk_box(cnode, Vector3(0.4, 4.8, 0.4), Vector3(sx, 2.4, dz), _mat_bridge)
			_mk_box(cnode, Vector3(ROAD_HALF_W * 2.0 + 2.0, 0.45, 0.55), Vector3(0.0, 5.0, dz), _mat_accent)
	elif kind == "tunnel":
		for sx in [-ROAD_HALF_W - 0.7, ROAD_HALF_W + 0.7]:
			_mk_box(cnode, Vector3(1.1, 6.2, CHUNK_LEN), Vector3(sx, 3.1, 0.0), _mat_tunnel)
		_mk_box(cnode, Vector3(ROAD_HALF_W * 2.0 + 2.5, 0.9, CHUNK_LEN), Vector3(0.0, 6.4, 0.0), _mat_tunnel)
		for dz in [-20.0, 0.0, 20.0]:
			_mk_box(cnode, Vector3(ROAD_HALF_W * 1.6, 0.18, 0.45), Vector3(0.0, 5.85, dz), _mat_accent)
	elif kind == "ramp":
		var rlane: float = float(LANE_X[_rng.randi() % 3])
		_mk_box(cnode, Vector3(3.2, 0.24, 7.5), Vector3(rlane, 0.55, 0.0), _mat_accent, Vector3(-11.0, 0.0, 0.0))
		_ramps.append({"z": zc, "x": rlane, "w": 2.0})
	elif _fx_high:
		# Tiang lampu neon sisi jalan
		for dz in [-15.0, 15.0]:
			for sx in [-ROAD_HALF_W - 2.2, ROAD_HALF_W + 2.2]:
				_mk_box(cnode, Vector3(0.32, 6.0, 0.32), Vector3(sx, 3.0, dz), _mat_dark)
				_mk_box(cnode, Vector3(1.6, 0.22, 0.35), Vector3(sx * 0.88, 5.9, dz), _mat_accent)

	_chunks.append({"node": cnode, "z_start": z0, "z_end": z0 + CHUNK_LEN, "kind": kind})

	# Spawn lalu lintas, rintangan, koin & pickup nitro (mulai chunk ke-2 agar start aman)
	if _chunk_idx >= 2:
		_populate_chunk(z0, kind)

	_next_chunk_z += CHUNK_LEN
	_chunk_idx += 1


func _populate_chunk(z0: float, kind: String) -> void:
	var diff_boost: float = 0.85 if _difficulty == "easy" else (1.25 if _difficulty == "hard" else 1.0)
	var rows: int = 2 if _distance < 400.0 else 3
	for r in range(rows):
		var rz: float = z0 + 10.0 + float(r) * (CHUNK_LEN / float(rows)) + _rng.randf_range(-3.0, 3.0)
		var free_lane: int = _rng.randi() % 3
		for li in range(3):
			var lx: float = float(LANE_X[li])
			if li == free_lane:
				# Koin baris atau pickup nitro di jalur bebas!
				if _rng.randf() < 0.22:
					_spawn_pickup("nitro", lx, rz)
				elif _rng.randf() < 0.65:
					for ci in range(3):
						_spawn_pickup("coin", lx, rz + float(ci - 1) * 3.6)
			elif _rng.randf() < (0.48 * diff_boost) and kind != "ramp":
				if _rng.randf() < 0.65:
					_spawn_traffic_car(lx, rz, li == 0)
				else:
					_spawn_barricade(lx, rz)


func _spawn_traffic_car(lx: float, lz: float, oncoming: bool) -> void:
	var n := Node3D.new()
	n.position = Vector3(lx, 0.0, lz)
	_world_root.add_child(n)
	var bm: Material = _traffic_mats[_rng.randi() % _traffic_mats.size()]
	_mk_box(n, Vector3(2.0, 0.75, 4.2), Vector3(0.0, 0.65, 0.0), bm)
	_mk_box(n, Vector3(1.65, 0.58, 2.0), Vector3(0.0, 1.25, -0.15 if not oncoming else 0.15), _mat_dark)
	# Lampu depan putih / belakang merah
	var lamp_z: float = -2.12 if oncoming else 2.12
	var tail_z: float = 2.12 if oncoming else -2.12
	for sx in [-0.68, 0.68]:
		_mk_box(n, Vector3(0.36, 0.22, 0.08), Vector3(sx, 0.68, lamp_z), _mat_line)
		_mk_box(n, Vector3(0.36, 0.22, 0.08), Vector3(sx, 0.68, tail_z), _mat_hazard)
	var vz: float = -_rng.randf_range(16.0, 26.0) if oncoming else _rng.randf_range(12.0, 20.0)
	_obstacles.append({"node": n, "kind": "car", "x": lx, "z": lz, "vz": vz, "hw": 1.15, "hl": 2.25, "near_done": false, "active": true})


func _spawn_barricade(lx: float, lz: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(lx, 0.0, lz)
	_world_root.add_child(n)
	_mk_box(n, Vector3(2.5, 0.95, 0.65), Vector3(0.0, 0.55, 0.0), _mat_hazard)
	_mk_box(n, Vector3(2.55, 0.22, 0.70), Vector3(0.0, 0.72, 0.0), _mat_line)
	_obstacles.append({"node": n, "kind": "barricade", "x": lx, "z": lz, "vz": 0.0, "hw": 1.35, "hl": 0.65, "near_done": true, "active": true})


func _spawn_pickup(kind: String, lx: float, lz: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(lx, 0.95, lz)
	_world_root.add_child(n)
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "coin":
		mi.mesh = _coin_cyl
		mi.material_override = _mat_coin
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	else:
		mi.mesh = _nitro_cyl
		mi.material_override = _mat_nitro
		mi.rotation_degrees = Vector3(0.0, 0.0, 18.0)
	n.add_child(mi)
	_pickups.append({"node": n, "kind": kind, "x": lx, "z": lz, "active": true})


func _process(delta: float) -> void:
	if not _started or _game_over:
		return
	var dt: float = minf(delta, 0.05)
	_time_s += dt
	if _invuln > 0.0:
		_invuln = maxf(0.0, _invuln - dt)
		if _player != null:
			_player.visible = (int(_invuln * 16.0) % 2) == 0 or _invuln <= 0.0
	if _combo_t > 0.0:
		_combo_t -= dt
		if _combo_t <= 0.0:
			_combo = 0
			if _combo_lbl != null:
				_combo_lbl.visible = false

	# Input kemudi kiri/kanan + NITRO + REM
	var steer: float = 0.0
	if _touch_pad != null:
		steer = clampf(_touch_pad.joystick_vector.x, -1.0, 1.0)
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer = -1.0
	elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer = 1.0

	var nos_held: bool = (_touch_pad != null and _touch_pad.is_held("nos")) or Input.is_key_pressed(KEY_N) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)
	var brake_held: bool = (_touch_pad != null and _touch_pad.is_held("brake")) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)

	var boosting: bool = false
	if nos_held and not _nos_locked and _nos > 1.0:
		boosting = true
		_nos = maxf(0.0, _nos - 28.0 * dt)
		if _nos <= 0.5:
			_nos_locked = true
	else:
		_nos = minf(100.0, _nos + 7.5 * dt)
		if _nos_locked and _nos >= 25.0:
			_nos_locked = false

	var base_spd: float = clampf(32.0 + _distance * 0.014, 32.0, 68.0) * _speed_mult
	var target_spd: float = base_spd + (22.0 if boosting else 0.0) - (16.0 if brake_held else 0.0)
	target_spd = maxf(18.0, target_spd)
	_speed = lerpf(_speed, target_spd, minf(1.0, 6.5 * dt))

	# Gerak maju (+Z) & geser jalur (-X = kanan di kamera menghadap +Z? Kamera di belakang -Z menghadap +Z: kanan layar = -X)
	_pz += _speed * dt
	_distance += _speed * dt
	var lat_spd: float = 15.5 * _turn_mult
	_px = clampf(_px - steer * lat_spd * dt, -ROAD_HALF_W + 1.15, ROAD_HALF_W - 1.15)

	# Cek ramp lompatan + gravitasi
	for rp in _ramps:
		if absf(_pz - float(rp["z"])) < 2.6 and absf(_px - float(rp["x"])) < float(rp["w"]) and _py <= 0.25:
			_pvy = 14.5
			_play_sfx("boost")
	if _py > 0.0 or _pvy > 0.0:
		_pvy -= 30.0 * dt
		_py += _pvy * dt
		if _py < 0.0:
			_py = 0.0
			_pvy = 0.0

	if _player != null:
		_player.position = Vector3(_px, 0.14 + _py, _pz)
		_player.rotation = Vector3(-clampf(_pvy * 0.028, -0.25, 0.35), -steer * 0.16, steer * 0.14)

	# Stream chunk baru di depan & hapus chunk jauh di belakang
	while _next_chunk_z < _pz + CHUNK_LEN * float(CHUNKS_AHEAD):
		_spawn_next_chunk()
	for i in range(_chunks.size() - 1, -1, -1):
		var c: Dictionary = _chunks[i] as Dictionary
		if float(c["z_end"]) < _pz - 55.0:
			var cn: Node3D = c["node"] as Node3D
			if cn != null and is_instance_valid(cn):
				cn.queue_free()
			_chunks.remove_at(i)
	for i in range(_ramps.size() - 1, -1, -1):
		if float((_ramps[i] as Dictionary)["z"]) < _pz - 40.0:
			_ramps.remove_at(i)

	# Update lalu lintas, tabrakan, & near-miss
	for i in range(_obstacles.size() - 1, -1, -1):
		var ob: Dictionary = _obstacles[i] as Dictionary
		var onode: Node3D = ob["node"] as Node3D
		if onode == null or not is_instance_valid(onode):
			_obstacles.remove_at(i)
			continue
		var oz: float = float(ob["z"]) + float(ob["vz"]) * dt
		ob["z"] = oz
		onode.position.z = oz
		if oz < _pz - 36.0:
			onode.queue_free()
			_obstacles.remove_at(i)
			continue
		var dx: float = absf(_px - float(ob["x"]))
		var dz: float = absf(_pz - oz)
		if bool(ob["active"]) and _py < 1.35:
			if dx < float(ob["hw"]) + 0.72 and dz < float(ob["hl"]) + 1.25:
				ob["active"] = false
				if _invuln <= 0.0:
					_on_hit_obstacle()
			elif not bool(ob["near_done"]) and dz < 2.8 and dx < float(ob["hw"]) + 1.95:
				ob["near_done"] = true
				_near_misses += 1
				_combo += 1
				_combo_t = 3.5
				_score += 30 * _combo
				_nos = minf(100.0, _nos + 10.0)
				_show_combo("NEAR MISS x%d! +%d" % [_combo, 30 * _combo])

	# Update pickup koin & nitro
	for i in range(_pickups.size() - 1, -1, -1):
		var pk: Dictionary = _pickups[i] as Dictionary
		var pnode: Node3D = pk["node"] as Node3D
		if pnode == null or not is_instance_valid(pnode):
			_pickups.remove_at(i)
			continue
		pnode.rotation.y += 3.2 * dt
		var pkz: float = float(pk["z"])
		if pkz < _pz - 25.0:
			pnode.queue_free()
			_pickups.remove_at(i)
			continue
		if absf(_px - float(pk["x"])) < 1.65 and absf(_pz - pkz) < 2.2:
			if String(pk["kind"]) == "coin":
				_coins += 1
				_score += 15
				_play_sfx("coin")
			else:
				_nos = minf(100.0, _nos + 35.0)
				_nos_locked = false
				_score += 25
				_play_sfx("boost")
			pnode.queue_free()
			_pickups.remove_at(i)

	# Skor jarak + kamera chase dinamis
	_score = maxi(_score, int(_distance * 0.6) + _coins * 15 + _near_misses * 30)
	if _cam != null:
		var sx_shake: float = 0.0
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - dt * 2.5)
			sx_shake = _rng.randf_range(-_shake, _shake) * 0.45
		var target_cam := Vector3(_px * 0.68 + sx_shake, 4.8 + _py * 0.45, _pz - 9.8)
		_cam.position = _cam.position.lerp(target_cam, minf(1.0, 10.0 * dt))
		_cam.look_at(Vector3(_px * 0.45, 1.3 + _py * 0.3, _pz + 18.0), Vector3.UP)
		_cam.fov = lerpf(_cam.fov, 72.0 if boosting else 60.0, minf(1.0, 6.0 * dt))

	_update_hud(boosting)


func _on_hit_obstacle() -> void:
	_hp -= 1
	_invuln = 1.6
	_shake = 1.0
	_combo = 0
	_speed = maxf(20.0, _speed * 0.55)
	_play_sfx("hit")
	if _hp <= 0:
		_trigger_game_over()


func _trigger_game_over() -> void:
	_game_over = true
	if _player != null:
		_player.visible = true
	_save_best_score()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("record_match_result"):
		var won_run: bool = _distance >= 800.0
		rc.call("record_match_result", {
			"mode": "racing",
			"map_id": _map_key,
			"won": won_run,
			"kills": _near_misses,
			"objectives": _coins,
			"duration_s": maxi(20, int(_time_s)),
			"difficulty": _difficulty,
			"placement": 1 if won_run else 3,
			"xp_delta": 50 if won_run else 20,
		})
	if _over_stats != null:
		_over_stats.text = "SKOR: %d  ·  REKOR: %d\nJarak: %d m  ·  Koin: %d  ·  Near-Miss: %d" % [_score, _best_score, int(_distance), _coins, _near_misses]
	if _over_box != null:
		_over_box.visible = true
	if _touch_pad != null:
		_touch_pad.visible = false


func _show_combo(txt: String) -> void:
	if _combo_lbl == null:
		return
	_combo_lbl.text = txt
	_combo_lbl.visible = true


func _play_sfx(kind: String) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.call("play_sfx", kind)


func _update_hud(boosting: bool) -> void:
	if _score_lbl != null:
		_score_lbl.text = "SKOR %d  ·  REKOR %d" % [_score, maxi(_best_score, _score)]
	if _dist_lbl != null:
		_dist_lbl.text = "%d m  ·  🪙 %d" % [int(_distance), _coins]
	if _spd_lbl != null:
		_spd_lbl.text = "%d KM/H" % int(_speed * 3.6)
	if _hp_lbl != null:
		var hearts: String = ""
		for _i in range(maxi(0, _hp)):
			hearts += "❤️"
		_hp_lbl.text = hearts if hearts != "" else "💔"
	if _touch_pad != null:
		_touch_pad.set_button_fill("nos", _nos / 100.0, _nos_locked)
		_touch_pad.set_button_glow("nos", boosting)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 12
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	# Bar atas: Skor, Jarak, Nyawa, & Keluar
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18; top.offset_right = -18; top.offset_top = 12; top.offset_bottom = 56
	top.add_theme_constant_override("separation", 14)
	root.add_child(top)

	_hp_lbl = Label.new()
	_hp_lbl.add_theme_font_size_override("font_size", 22)
	top.add_child(_hp_lbl)

	_score_lbl = Label.new()
	_score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_lbl.add_theme_font_size_override("font_size", 20)
	_score_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.22))
	top.add_child(_score_lbl)

	_dist_lbl = Label.new()
	_dist_lbl.add_theme_font_size_override("font_size", 18)
	_dist_lbl.add_theme_color_override("font_color", Color(0.24, 0.94, 1.0))
	top.add_child(_dist_lbl)

	var exit_btn := Button.new()
	exit_btn.text = "✕ LOBI"
	exit_btn.custom_minimum_size = Vector2(92, 38)
	exit_btn.pressed.connect(func(): exit_requested.emit())
	top.add_child(exit_btn)

	_spd_lbl = Label.new()
	_spd_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_spd_lbl.offset_left = -90; _spd_lbl.offset_right = 90; _spd_lbl.offset_top = 56; _spd_lbl.offset_bottom = 86
	_spd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spd_lbl.add_theme_font_size_override("font_size", 18)
	_spd_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	root.add_child(_spd_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_combo_lbl.offset_left = -160; _combo_lbl.offset_right = 160; _combo_lbl.offset_top = 92; _combo_lbl.offset_bottom = 128
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.add_theme_font_size_override("font_size", 22)
	_combo_lbl.add_theme_color_override("font_color", Color(0.18, 0.98, 0.62))
	_combo_lbl.visible = false
	root.add_child(_combo_lbl)

	# Kontrol sentuh UnifiedTouchPad: kiri geser jalur, kanan NITRO & REM
	_touch_pad = UnifiedTouchPad.new()
	root.add_child(_touch_pad)
	_touch_pad.setup_buttons([
		{"id": "nos",   "icon": "dash",  "label": "NITRO", "col": Color(1.0, 0.78, 0.12), "r": 74.0, "off": Vector2(-120.0, -135.0)},
		{"id": "brake", "icon": "brake", "label": "REM",   "col": Color(0.92, 0.24, 0.24), "r": 60.0, "off": Vector2(-280.0, -115.0)},
	], true)

	# Overlay Game Over
	_over_box = CenterContainer.new()
	_over_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over_box.visible = false
	root.add_child(_over_box)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.16, 0.94)
	sb.border_color = Color(0.16, 0.88, 1.0, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 24; sb.content_margin_right = 24
	sb.content_margin_top = 20; sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	_over_box.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var ttl := Label.new()
	ttl.text = "🏁 STREET RUNNER SELESAI"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 24)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.18))
	v.add_child(ttl)

	_over_stats = Label.new()
	_over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_stats.add_theme_font_size_override("font_size", 16)
	_over_stats.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	v.add_child(_over_stats)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	v.add_child(btns)

	var retry_b := UiTheme.hex_btn("MAIN LAGI ▶", Color(0.14, 0.72, 0.42), 17, Vector2(180, 50))
	retry_b.pressed.connect(func(): restart_requested.emit())
	btns.add_child(retry_b)

	var lobby_b := UiTheme.hex_btn("KEMBALI KE LOBI", Color(0.22, 0.36, 0.62), 16, Vector2(206, 50))
	lobby_b.pressed.connect(func(): exit_requested.emit())
	btns.add_child(lobby_b)


func _exit_tree() -> void:
	_started = false
	_chunks.clear()
	_obstacles.clear()
	_pickups.clear()
	_ramps.clear()
