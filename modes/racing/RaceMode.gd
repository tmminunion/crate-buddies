extends Node3D

const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
# Pengelola Mode CUP RACING (CTR-Style Arcade Kart Racing):
#   - 6 pembalap (1 pemain + 5 AI), 3-2-1-GO countdown, kamera chase dinamis dengan FOV boost
#   - 6 Senjata/Item CTR: Turbo, Misil, Triple Misil, Perisai, Bom, Shockwave
#   - HUD sentuh presisi: STIR ANALOG berputar (kiri) + GAS, REM/MUNDUR, DRIFT/BOOST, & SENJATA (kanan)

const RaceTrackScript = preload("res://modes/racing/RaceTrack.gd")
const KartRacerScript = preload("res://modes/racing/KartRacer.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const UnifiedTouchPad = preload("res://scripts/UnifiedTouchPad.gd")

signal exit_requested
signal restart_requested

const AI_NAMES: Array = ["NITRO BOT", "TURBO REX", "DRIFT MAX", "BLITZ CUP", "APEX Z"]
const ITEM_LABELS: Dictionary = {
	"": "SENJATA\nKOSONG",
	"turbo": "TURBO\n⚡",
	"missile": "MISIL\n🚀",
	"triple_missile": "3x MISIL\n🚀🚀",
	"shield": "PERISAI\n🛡",
	"bomb": "BOM\n💣",
	"shockwave": "SHOCK\nWAVE 💥",
}
const ITEM_COLORS: Dictionary = {
	"": Color(0.20, 0.24, 0.34, 0.85),
	"turbo": Color(0.14, 0.86, 0.44),
	"missile": Color(0.96, 0.32, 0.20),
	"triple_missile": Color(0.92, 0.16, 0.38),
	"shield": Color(0.18, 0.84, 1.0),
	"bomb": Color(0.98, 0.68, 0.12),
	"shockwave": Color(0.68, 0.24, 0.98),
}

var track_id: String = "island"
var total_laps: int = 3
var difficulty: String = "normal"
var player_color_idx: int = 0
var _sfx_owner: Node = null

var _track: Node3D
var _racers: Array = []
var _player: Node3D = null
var _cam: Camera3D
var _pl_seg: int = -1
var _tun_t: float = 0.0                 # 0 = di luar terowongan, 1 = di dalam
var _tun_base: Dictionary = {}
var _tun_omni: OmniLight3D = null
var _missiles: Array = []
var _bombs: Array = []

var _countdown: float = 3.2
var _last_cd_int: int = 4
var _race_active: bool = false
var _race_over: bool = false
var _race_time: float = 0.0

# Input sentuh & keyboard
var _wheel: SteeringWheel
var _hold_gas: bool = false
var _hold_brake: bool = false
var _hold_drift: bool = false

# HUD nodes
var _canvas: CanvasLayer
var _pos_lbl: Label
var _lap_lbl: Label
var _time_lbl: Label
var _speed_lbl: Label
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _cd_lbl: Label
var _touch_pad: Control
var _drift_bar: ProgressBar
var _finish_overlay: Control
var _finish_title: Label
var _finish_list: Label


# ---------------------------------------------------------------- Roda Stir Analog Interaktif
class SteeringWheel extends Control:
	var steer_val: float = 0.0       # +1.0 = kiri, -1.0 = kanan
	var _touch_id: int = -1
	var _vis_angle: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(184, 184)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		var ctr := size * 0.5
		if ev is InputEventScreenTouch:
			var st := ev as InputEventScreenTouch
			if st.pressed and _touch_id == -1:
				_touch_id = st.index
				_update_from_pos(st.position - ctr)
				accept_event()
			elif not st.pressed and st.index == _touch_id:
				_touch_id = -1
				steer_val = 0.0
				accept_event()
		elif ev is InputEventScreenDrag:
			var sd := ev as InputEventScreenDrag
			if sd.index == _touch_id:
				_update_from_pos(sd.position - ctr)
				accept_event()
		elif ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_touch_id = 99
					_update_from_pos(mb.position - ctr)
				else:
					_touch_id = -1
					steer_val = 0.0
				accept_event()
		elif ev is InputEventMouseMotion and _touch_id == 99:
			_update_from_pos((ev as InputEventMouseMotion).position - ctr)
			accept_event()

	func _update_from_pos(rel: Vector2) -> void:
		var max_x: float = maxf(size.x * 0.38, 1.0)
		# Geser ke kiri (rel.x < 0) -> steer_val positif (+1), geser ke kanan -> negatif (-1)
		steer_val = clampf(-rel.x / max_x, -1.0, 1.0)

	func _process(delta: float) -> void:
		var target_ang: float = -steer_val * 1.25
		_vis_angle = lerpf(_vis_angle, target_ang, minf(1.0, 14.0 * delta))
		queue_redraw()

	func _draw() -> void:
		var ctr := size * 0.5
		var rad: float = minf(size.x, size.y) * 0.44
		# Latar transparan gelap
		draw_circle(ctr, rad + 6.0, Color(0.05, 0.09, 0.18, 0.58))
		# Lingkaran luar stir
		draw_arc(ctr, rad, 0.0, TAU, 48, Color(0.14, 0.20, 0.30, 0.95), 18.0, true)
		draw_arc(ctr, rad, 0.0, TAU, 48, Color(0.22, 0.86, 1.0, 0.85), 4.0, true)

		# 3 Palang stir ikut berputar sesuai _vis_angle
		for a_off in [0.0, PI * 0.72, -PI * 0.72]:
			var a: float = _vis_angle - PI * 0.5 + a_off
			var p_end := ctr + Vector2(cos(a), sin(a)) * (rad - 6.0)
			draw_line(ctr, p_end, Color(0.24, 0.30, 0.42, 0.96), 11.0, true)

		# Penanda merah di puncak atas stir (top-center marker)
		var top_a: float = _vis_angle - PI * 0.5
		var top_p := ctr + Vector2(cos(top_a), sin(top_a)) * rad
		draw_circle(top_p, 8.5, Color(1.0, 0.28, 0.20))

		# Pusat stir (klakson / emblem emas)
		draw_circle(ctr, 24.0, Color(0.08, 0.12, 0.22))
		draw_arc(ctr, 24.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.16), 3.5, true)


func start_mode(cfg: Dictionary) -> void:
	var opts: Dictionary = cfg.get("options", {})
	start_race(
		String(cfg.get("map", "island")),
		int(opts.get("laps", 3)),
		String(cfg.get("difficulty", "normal")),
		int(cfg.get("player_color", 0)),
		cfg.get("sfx_owner", null)
	)

func start_race(map_key: String, laps: int, diff: String, p_color: int, sfx_node: Node) -> void:
	track_id = map_key
	total_laps = clampi(laps, 1, 5)
	difficulty = diff
	player_color_idx = p_color
	_sfx_owner = sfx_node

	_track = Node3D.new()
	_track.set_script(RaceTrackScript)
	add_child(_track)
	_track.build_track(track_id)

	_cam = Camera3D.new()
	_cam.fov = 56.0
	_cam.far = 520.0
	add_child(_cam)
	_cam.current = true

	_spawn_racers()
	_build_hud()
	_snap_camera()

func _spawn_racers() -> void:
	_racers.clear()
	var base_skill: float = 0.88 if difficulty == "easy" else (1.06 if difficulty == "hard" else 0.97)
	for i in range(6):
		var is_p: bool = (i == 5)
		var cidx: int = player_color_idx if is_p else ((player_color_idx + i + 1) % TeamColors.NAMES.size())
		var rname: String = "KAMU" if is_p else String(AI_NAMES[i % AI_NAMES.size()])
		var skill: float = base_skill + (float(4 - i) * 0.015)
		var grid: Dictionary = _track.get_start_grid_transform(i)
		var kart := Node3D.new()
		kart.set_script(KartRacerScript)
		add_child(kart)
		kart.setup_racer(i, rname, cidx, is_p, skill, grid)
		_racers.append(kart)
		if is_p:
			_player = kart

func _snap_camera() -> void:
	if _player == null or _cam == null:
		return
	var fwd := Vector3(sin(_player.yaw), 0.0, cos(_player.yaw))
	_cam.position = _player.global_position - fwd * 10.5 + Vector3(0, 5.2, 0)
	_cam.look_at(_player.global_position + fwd * 6.0 + Vector3(0, 1.2, 0), Vector3.UP)

func _play_sfx(name: String, vol: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.play_sfx(name, vol)

func _show_banner(txt: String) -> void:
	if _banner_lbl != null:
		_banner_lbl.text = txt
		_banner_lbl.visible = true
		_banner_timer = 2.0

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_lbl != null:
			_banner_lbl.visible = false

	# Countdown 3 - 2 - 1 - GO!
	if not _race_active and not _race_over:
		_countdown -= delta
		var c_int: int = int(ceilf(_countdown))
		if c_int != _last_cd_int:
			_last_cd_int = c_int
			if c_int >= 1 and c_int <= 3:
				_cd_lbl.text = str(c_int)
				_cd_lbl.modulate = Color(1.0, 0.80, 0.14) if c_int > 1 else Color(1.0, 0.35, 0.22)
				_play_sfx("switch")
			elif c_int <= 0:
				_race_active = true
				_cd_lbl.text = "GO!!"
				_cd_lbl.modulate = Color(0.16, 0.96, 0.48)
				_play_sfx("build", 1.5)
				var tw := create_tween()
				tw.tween_interval(0.75)
				tw.tween_callback(func():
					if is_instance_valid(_cd_lbl):
						_cd_lbl.visible = false
				)

	if _race_active:
		_race_time += delta

	# Input kemudi halus dari Pad Joystick Kiri (deadzone + kurva progresif agar tidak terlalu sensitif) + Keyboard
	var p_steer: float = 0.0
	if _touch_pad != null:
		var jx: float = _touch_pad.joystick_vector.x
		var deadzone: float = 0.15
		if absf(jx) > deadzone:
			var mag: float = clampf((absf(jx) - deadzone) / (1.0 - deadzone), 0.0, 1.0)
			# Geser kiri (jx < 0) -> p_steer positif (+1 belok kiri), geser kanan -> negatif (-1 belok kanan)
			p_steer = -signf(jx) * pow(mag, 1.55)
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		p_steer = 1.0
	elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		p_steer = -1.0
	var p_gas: bool = (_touch_pad != null and _touch_pad.is_held("gas")) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var p_brake: bool = (_touch_pad != null and _touch_pad.is_held("brake")) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var p_drift: bool = (_touch_pad != null and _touch_pad.is_held("drift")) or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SPACE)

	var leader_prog: float = 0.0
	for r in _racers:
		leader_prog = maxf(leader_prog, float(r.race_progress))

	for r in _racers:
		r.step_racer(delta, _track, _race_active, total_laps, _race_time, p_steer, p_gas, p_brake, p_drift, leader_prog, self)

	# Tabrakan antar kart
	for i in range(_racers.size()):
		for j in range(i + 1, _racers.size()):
			var a: Node3D = _racers[i]
			var b: Node3D = _racers[j]
			var diff: Vector3 = b.global_position - a.global_position
			diff.y = 0.0
			var d: float = diff.length()
			if d > 0.01 and d < 2.2:
				var push: Vector3 = diff.normalized() * (2.2 - d) * 0.5
				a.global_position -= push
				b.global_position += push

	_update_projectiles(delta)
	_update_tunnel_fx(delta)
	_update_camera(delta)
	_update_hud()

# Terowongan: redupkan matahari/ambient & nyalakan lampu di atas kart pemain saat di dalam
func _tunnel_env() -> Dictionary:
	var o = _sfx_owner
	var d: Dictionary = {}
	if o != null and o.get("_sun") != null:
		d["sun"] = o.get("_sun")
		d["fill"] = o.get("_fill_light")
		var we = o.get("_world_env")
		if we != null and we.environment != null:
			d["env"] = we.environment
	return d

func _update_tunnel_fx(delta: float) -> void:
	if _player == null or _track == null or not _track.has_tunnel:
		return
	var proj: Dictionary = _track.project_position(_player.global_position, _pl_seg)
	_pl_seg = int(proj["seg"])
	_tun_t = move_toward(_tun_t, 1.0 if _track.is_tunnel(_pl_seg) else 0.0, delta * 2.2)
	var nd: Dictionary = _tunnel_env()
	if _tun_base.is_empty() and not nd.is_empty():
		if nd.has("sun") and is_instance_valid(nd["sun"]):
			_tun_base["sun"] = (nd["sun"] as DirectionalLight3D).light_energy
		if nd.has("fill") and nd["fill"] != null and is_instance_valid(nd["fill"]):
			_tun_base["fill"] = (nd["fill"] as DirectionalLight3D).light_energy
		if nd.has("env"):
			_tun_base["amb"] = (nd["env"] as Environment).ambient_light_energy
	var k: float = lerpf(1.0, 0.22, _tun_t)
	if _tun_base.has("sun") and nd.has("sun") and is_instance_valid(nd["sun"]):
		(nd["sun"] as DirectionalLight3D).light_energy = float(_tun_base["sun"]) * k
	if _tun_base.has("fill") and nd.has("fill") and nd["fill"] != null and is_instance_valid(nd["fill"]):
		(nd["fill"] as DirectionalLight3D).light_energy = float(_tun_base["fill"]) * k
	if _tun_base.has("amb") and nd.has("env"):
		(nd["env"] as Environment).ambient_light_energy = float(_tun_base["amb"]) * lerpf(1.0, 0.45, _tun_t)
	if _tun_omni == null:
		_tun_omni = OmniLight3D.new()
		_tun_omni.omni_range = 20.0
		_tun_omni.light_color = Color(1.0, 0.93, 0.78)
		_tun_omni.position = Vector3(0.0, 4.2, 0.0)
		_player.add_child(_tun_omni)
	_tun_omni.light_energy = 2.4 * _tun_t
	_tun_omni.visible = _tun_t > 0.01

func _exit_tree() -> void:
	# kembalikan pencahayaan dunia bila keluar mode saat berada di terowongan
	if _tun_base.is_empty():
		return
	var nd: Dictionary = _tunnel_env()
	if nd.has("sun") and is_instance_valid(nd["sun"]) and _tun_base.has("sun"):
		(nd["sun"] as DirectionalLight3D).light_energy = float(_tun_base["sun"])
	if nd.has("fill") and nd["fill"] != null and is_instance_valid(nd["fill"]) and _tun_base.has("fill"):
		(nd["fill"] as DirectionalLight3D).light_energy = float(_tun_base["fill"])
	if nd.has("env") and _tun_base.has("amb"):
		(nd["env"] as Environment).ambient_light_energy = float(_tun_base["amb"])

func _update_camera(delta: float) -> void:
	if _player == null or _cam == null:
		return
	var fwd := Vector3(sin(_player.yaw), 0.0, cos(_player.yaw))
	var dist: float = (11.2 if _player.boost_timer > 0.0 else 9.8) - _tun_t * 1.6
	var cam_h: float = lerpf(4.9, 3.3, _tun_t)   # di terowongan kamera turun agar tidak menembus atap
	var target_pos: Vector3 = _player.global_position - fwd * dist + Vector3(0, cam_h, 0)
	_cam.position = _cam.position.lerp(target_pos, minf(1.0, 7.5 * delta))
	_cam.look_at(_player.global_position + fwd * 7.0 + Vector3(0, 1.3, 0), Vector3.UP)
	var target_fov: float = 68.0 if _player.boost_timer > 0.0 else (60.0 if _player.is_drifting else 55.0)
	_cam.fov = lerpf(_cam.fov, target_fov, 6.0 * delta)

func _get_sorted_standings() -> Array:
	var list: Array = _racers.duplicate()
	list.sort_custom(func(a, b):
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.race_progress > b.race_progress
	)
	return list

func _update_hud() -> void:
	if _player == null:
		return
	var standings: Array = _get_sorted_standings()
	var rank: int = standings.find(_player) + 1
	_pos_lbl.text = "POS %d/6" % rank
	_lap_lbl.text = "LAP %d/%d" % [mini(_player.lap, total_laps), total_laps]
	var mins: int = int(_race_time) / 60
	var secs: float = fmod(_race_time, 60.0)
	_time_lbl.text = "%02d:%04.1f" % [mins, secs]
	_speed_lbl.text = "%d KM/H" % int(roundf(absf(_player.speed) * 3.8))

	if _drift_bar != null:
		_drift_bar.value = clampf(_player.drift_charge / 2.2 * 100.0, 0.0, 100.0)

	if _touch_pad != null:
		var it: String = _player.held_item
		var short_lbl: String = String(ITEM_LABELS.get(it, "")).split("\n")[0] if it != "" else ""
		_touch_pad.update_button("item", short_lbl, ITEM_COLORS.get(it, ITEM_COLORS[""]))

# ---------------------------------------------------------------- 6 Senjata & Item CTR
func use_racer_item(racer: Node3D) -> void:
	if racer == null or racer.held_item == "" or not _race_active:
		return
	var it: String = racer.held_item
	racer.held_item = ""
	if it == "turbo":
		racer.apply_boost(2.2)
		if racer.is_player:
			_play_sfx("build", 1.2)
			_show_banner("TURBO BOOST AKTIF!!")
	elif it == "shield":
		racer.shield_timer = 7.5
		if racer.is_player:
			_play_sfx("switch", 1.0)
			_show_banner("PERISAI ENERGI AKTIF!")
	elif it == "missile":
		_spawn_missile(racer, 0.0)
		if racer.is_player:
			_play_sfx("explosion", -3.0)
			_show_banner("MISIL PELACAK DILUNCURKAN!")
	elif it == "triple_missile":
		for ang_off in [-0.22, 0.0, 0.22]:
			_spawn_missile(racer, ang_off)
		if racer.is_player:
			_play_sfx("explosion", 0.5)
			_show_banner("TRIPLE MISIL DILUNCURKAN!!")
	elif it == "bomb":
		_spawn_bomb(racer)
		if racer.is_player:
			_play_sfx("drop")
			_show_banner("BOM DIJATUHKAN DI BELAKANG!")
	elif it == "shockwave":
		_trigger_shockwave(racer)

func _trigger_shockwave(owner_r: Node3D) -> void:
	var origin: Vector3 = owner_r.global_position
	# Efek cincin gelombang kejut 3D
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.0
	tor.outer_radius = 1.5
	ring.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.30, 1.0, 0.90)
	mat.emission_enabled = true
	mat.emission = Color(0.80, 0.35, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.position = origin + Vector3(0, 0.7, 0)
	add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(11.0, 1.0, 11.0), 0.45)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(ring.queue_free)

	var hits: int = 0
	for r in _racers:
		if r == owner_r:
			continue
		if Vector2(origin.x - r.global_position.x, origin.z - r.global_position.z).length() < 14.5:
			if r.apply_hit():
				hits += 1
				if r.is_player:
					_play_sfx("explosion", 0.6)
					_show_banner("TERKENA SHOCKWAVE LAWAN!")
	if owner_r.is_player:
		_play_sfx("explosion", 1.0)
		_show_banner("SHOCKWAVE!! (%d LAWAN TERPENTAL)" % hits if hits > 0 else "SHOCKWAVE AKTIF!")

func _spawn_missile(owner_r: Node3D, yaw_offset: float) -> void:
	var standings: Array = _get_sorted_standings()
	var idx: int = standings.find(owner_r)
	var target_r: Node3D = standings[idx - 1] if idx > 0 else standings[0]
	if target_r == owner_r:
		target_r = null
	var m_yaw: float = owner_r.yaw + yaw_offset
	var fwd := Vector3(sin(m_yaw), 0.0, cos(m_yaw))
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.45
	sph.height = 0.9
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.30, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.10)
	mat.emission_energy_multiplier = 2.0
	mi.material_override = mat
	var start_p: Vector3 = owner_r.global_position + fwd * 2.4 + Vector3(0, 0.9, 0)
	mi.position = start_p
	add_child(mi)
	_missiles.append({"node": mi, "owner": owner_r, "target": target_r, "pos": start_p, "dir": fwd, "life": 5.0})

func _spawn_bomb(owner_r: Node3D) -> void:
	var fwd := Vector3(sin(owner_r.yaw), 0.0, cos(owner_r.yaw))
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.62
	sph.height = 1.24
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.14, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.25, 0.10)
	mat.emission_energy_multiplier = 1.1
	mi.material_override = mat
	var bpos: Vector3 = owner_r.global_position - fwd * 2.8 + Vector3(0, 0.65, 0)
	mi.position = bpos
	add_child(mi)
	_bombs.append({"node": mi, "owner": owner_r, "pos": bpos, "arm": 0.45, "life": 18.0})

func _update_projectiles(delta: float) -> void:
	var keep_m: Array = []
	for m in _missiles:
		m["life"] = float(m["life"]) - delta
		var node: Node3D = m["node"]
		var hit_done: bool = false
		if float(m["life"]) > 0.0 and is_instance_valid(node):
			var pos: Vector3 = m["pos"]
			var dir: Vector3 = m["dir"]
			var tgt: Node3D = m["target"]
			if tgt != null and is_instance_valid(tgt) and not tgt.finished:
				var to_t: Vector3 = tgt.global_position + Vector3(0, 0.8, 0) - pos
				to_t.y = 0.0
				if to_t.length_squared() > 0.1:
					dir = dir.lerp(to_t.normalized(), minf(1.0, 7.5 * delta)).normalized()
			pos += dir * 56.0 * delta
			m["pos"] = pos
			m["dir"] = dir
			node.position = pos
			for r in _racers:
				if r == m["owner"]:
					continue
				if Vector2(pos.x - r.global_position.x, pos.z - r.global_position.z).length() < 2.2:
					if r.apply_hit() and r.is_player:
						_play_sfx("explosion", 0.5)
						_show_banner("TERKENA MISIL!")
					hit_done = true
					break
		if hit_done or float(m["life"]) <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
		else:
			keep_m.append(m)
	_missiles = keep_m

	var keep_b: Array = []
	for b in _bombs:
		b["life"] = float(b["life"]) - delta
		b["arm"] = maxf(0.0, float(b["arm"]) - delta)
		var node: Node3D = b["node"]
		var hit_done: bool = false
		if float(b["life"]) > 0.0 and is_instance_valid(node) and float(b["arm"]) <= 0.0:
			var bpos: Vector3 = b["pos"]
			for r in _racers:
				if Vector2(bpos.x - r.global_position.x, bpos.z - r.global_position.z).length() < 2.1:
					if r.apply_hit() and r.is_player:
						_play_sfx("explosion", 0.5)
						_show_banner("KENA BOM LINTASAN!")
					hit_done = true
					break
		if hit_done or float(b["life"]) <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
		else:
			keep_b.append(b)
	_bombs = keep_b

func on_player_drift_boost(tier: int) -> void:
	_play_sfx("switch", 1.2)
	var names: Array = ["", "MINI TURBO!", "SUPER TURBO!!", "ULTRA TURBO CTR!!!"]
	_show_banner(String(names[clampi(tier, 1, 3)]))

func on_player_pad_boost() -> void:
	_play_sfx("build", 0.5)
	_show_banner("BOOST PAD!!")

func on_player_got_item(it: String) -> void:
	_play_sfx("switch", 0.5)
	_show_banner("SENJATA: " + String(ITEM_LABELS.get(it, it.to_upper())).replace("\n", " "))

func on_racer_finished(racer: Node3D) -> void:
	if racer.is_player and not _race_over:
		_race_over = true
		var standings: Array = _get_sorted_standings()
		var rank: int = standings.find(_player) + 1
		_play_sfx("victory" if rank <= 3 else "defeat", 1.0)
		_show_finish_screen(rank, standings)

func _show_finish_screen(rank: int, standings: Array) -> void:
	if _finish_overlay == null:
		return
	_finish_title.text = "JUARA 1! PODIUM EMAS!" if rank == 1 else ("PODIUM #%d!" % rank if rank <= 3 else "FINIS POSISI #%d" % rank)
	if rank <= 3:
		_finish_overlay.anchor_top = 0.56
		VictoryShowcase.launch(self, Color(0.96, 0.42, 0.14), Color(1.0, 0.84, 0.18), 3)
	var lines: Array = []
	for i in range(standings.size()):
		var r: Node3D = standings[i]
		var tag: String = " ◀ KAMU" if r.is_player else ""
		var t_str: String = "%05.2fs" % r.finish_time if r.finished else "Berjalan..."
		lines.append("#%d  %s%s   (%s)" % [i + 1, r.racer_name, tag, t_str])
	_finish_list.text = "\n".join(lines)
	_finish_overlay.visible = true

# ---------------------------------------------------------------- HUD Sentuh: STIR + GAS + REM + DRIFT + SENJATA
func _make_box(bg: Color, radius: int, border: Color = Color(0.05, 0.08, 0.14), bw: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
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
	l.add_theme_constant_override("outline_size", 6)
	return l

func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 15
	add_child(_canvas)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.add_child(root)

	# Bar Atas: POS | LAP | WAKTU | SPEED | KELUAR
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 18
	top_bar.offset_right = -18
	top_bar.offset_top = 14
	top_bar.offset_bottom = 68
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)

	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.88), 18, Color(1.0, 0.80, 0.14), 3))
	top_bar.add_child(info_panel)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 20)
	info_panel.add_child(ih)
	_pos_lbl = _hud_lbl("POS 6/6", 24, Color(1.0, 0.84, 0.16))
	_lap_lbl = _hud_lbl("LAP 1/3", 22, Color(0.22, 0.90, 1.0))
	_time_lbl = _hud_lbl("00:00.0", 20, Color(0.95, 0.97, 1.0))
	_speed_lbl = _hud_lbl("0 KM/H", 20, Color(0.18, 0.94, 0.50))
	for lb in [_pos_lbl, _lap_lbl, _time_lbl, _speed_lbl]:
		lb.custom_minimum_size = Vector2(115, 0)
		ih.add_child(lb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp)

	var exit_btn := Button.new()
	exit_btn.text = "◀ Lobi"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.custom_minimum_size = Vector2(116, 48)
	exit_btn.add_theme_font_size_override("font_size", 18)
	exit_btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.30, 0.44, 0.92), 18))
	exit_btn.pressed.connect(func(): exit_requested.emit())
	top_bar.add_child(exit_btn)

	_banner_lbl = _hud_lbl("", 24, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -280
	_banner_lbl.offset_right = 280
	_banner_lbl.offset_top = 80
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	_cd_lbl = _hud_lbl("3", 96, Color(1.0, 0.82, 0.14))
	_cd_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cd_lbl.offset_left = -160
	_cd_lbl.offset_right = 160
	_cd_lbl.offset_top = -70
	_cd_lbl.offset_bottom = 70
	root.add_child(_cd_lbl)

	# Kiri Bawah: Pad Joystick seragam (sama seperti mode lain) + Kanan Bawah: Tombol Bulat Multi-Touch
	_touch_pad = UnifiedTouchPad.new()
	root.add_child(_touch_pad)
	_touch_pad.setup_buttons([
		{"id": "gas",   "icon": "gas",   "label": "GAS",   "col": Color(0.14, 0.82, 0.44), "r": 58.0, "off": Vector2(-112.0, -118.0)},
		{"id": "brake", "icon": "brake", "label": "REM",   "col": Color(0.88, 0.22, 0.22), "r": 46.0, "off": Vector2(-244.0, -104.0)},
		{"id": "drift", "icon": "drift", "label": "DRIFT", "col": Color(1.0, 0.52, 0.12),  "r": 48.0, "off": Vector2(-104.0, -248.0)},
		{"id": "item",  "icon": "item",  "label": "",      "col": ITEM_COLORS[""],         "r": 44.0, "off": Vector2(-236.0, -234.0)},
	], true)
	_touch_pad.button_pressed.connect(func(btn_id: String):
		if btn_id == "item":
			use_racer_item(_player)
	)

	_drift_bar = ProgressBar.new()
	_drift_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_drift_bar.offset_right = -44
	_drift_bar.offset_left = -286
	_drift_bar.offset_bottom = -306
	_drift_bar.offset_top = -320
	_drift_bar.show_percentage = false
	root.add_child(_drift_bar)

	# Overlay Podium Finis
	_finish_overlay = CenterContainer.new()
	_finish_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finish_overlay.visible = false
	root.add_child(_finish_overlay)

	var fpanel := PanelContainer.new()
	fpanel.custom_minimum_size = Vector2(520, 0)
	fpanel.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.13, 0.25, 0.96), 26, Color(1.0, 0.80, 0.14), 5))
	_finish_overlay.add_child(fpanel)
	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", 24)
	fm.add_theme_constant_override("margin_right", 24)
	fm.add_theme_constant_override("margin_top", 22)
	fm.add_theme_constant_override("margin_bottom", 22)
	fpanel.add_child(fm)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 14)
	fm.add_child(fv)
	_finish_title = _hud_lbl("JUARA 1!", 34, Color(1.0, 0.82, 0.16))
	fv.add_child(_finish_title)
	_finish_list = _hud_lbl("", 18, Color(0.95, 0.97, 1.0))
	fv.add_child(_finish_list)

	var fbtns := HBoxContainer.new()
	fbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	fbtns.add_theme_constant_override("separation", 14)
	fv.add_child(fbtns)
	var again_btn := Button.new()
	again_btn.text = "BALAP LAGI ▶"
	again_btn.focus_mode = Control.FOCUS_NONE
	again_btn.custom_minimum_size = Vector2(200, 56)
	again_btn.add_theme_font_size_override("font_size", 20)
	again_btn.add_theme_stylebox_override("normal", _make_box(Color(0.14, 0.82, 0.44), 20))
	again_btn.pressed.connect(func(): restart_requested.emit())
	fbtns.add_child(again_btn)

	var lobby_btn := Button.new()
	lobby_btn.text = "KEMBALI KE LOBI"
	lobby_btn.focus_mode = Control.FOCUS_NONE
	lobby_btn.custom_minimum_size = Vector2(200, 56)
	lobby_btn.add_theme_font_size_override("font_size", 18)
	lobby_btn.add_theme_stylebox_override("normal", _make_box(Color(0.26, 0.34, 0.48), 20))
	lobby_btn.pressed.connect(func(): exit_requested.emit())
	fbtns.add_child(lobby_btn)
