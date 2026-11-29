extends Node3D
# Pembalap Kart Arcade ala CTR dengan Suspensi 3D Dinamis:
#   - Model 3D Kart low-poly + karakter buddy.glb + 4 shock absorber + roda depan berbelok
#   - Suspensi pegas-damper: body roll saat belok/drift, pitch squat saat gas/boost, nose-dive saat rem, getaran jalan & pantulan mendarat
#   - Kemudi progresif halus (tidak terlalu sensitif) + Hop & Power Slide Drift 3-tier Mini-Turbo
#   - 6 Item CTR: Turbo Boost, Homing Missile, Triple Missile, Energy Shield, Rear Bomb, Shockwave

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")

const MAX_SPEED: float = 34.0
const BOOST_BONUS: float = 15.5
const ACCEL: float = 28.0
const BRAKE_DECEL: float = 36.0
const TURN_RATE: float = 1.78
const DRIFT_TURN_BONUS: float = 1.32

var racer_index: int = 0
var racer_name: String = "KAMU"
var color_idx: int = 0
var is_player: bool = false
var ai_skill: float = 1.0          # easy: 0.88, normal: 0.98, hard: 1.07

var speed: float = 0.0
var yaw: float = 0.0
var steer_input: float = 0.0
var is_drifting: bool = false
var drift_dir: float = 0.0         # -1 kiri, +1 kanan
var drift_charge: float = 0.0      # 0..3 detik (3 tier mini-turbo)
var boost_timer: float = 0.0
var shield_timer: float = 0.0
var spin_timer: float = 0.0
var hop_y: float = 0.0
var hop_vy: float = 0.0

var held_item: String = ""
var lap: int = 1
var last_seg: int = 0
var max_seg_seen: int = 0
var race_progress: float = 0.0
var finished: bool = false
var finish_time: float = 0.0

var _kart_root: Node3D
var _body_pivot: Node3D            # Pivot chassis + pembalap terpisah dari roda untuk suspensi!
var _wheels: Array = []
var _front_pivots: Array = []      # Pivot roda depan agar ikut berbelok visual
var _flame_l: MeshInstance3D
var _flame_r: MeshInstance3D
var _spark_mat: StandardMaterial3D
var _shield_mesh: MeshInstance3D
var _ai_lane: float = 0.0
var _ai_item_cd: float = 2.0
var _pad_cd: float = 0.0

# State fisika suspensi pegas-damper
var _susp_y: float = 0.0
var _susp_vy: float = 0.0
var _pitch_ang: float = 0.0
var _roll_ang: float = 0.0
var _road_t: float = 0.0
var _last_throttle: float = 0.0
var _last_braking: bool = false
var _is_offroad: bool = false
var _was_in_air: bool = false

func setup_racer(idx: int, rname: String, cidx: int, player_flag: bool, skill: float, start_info: Dictionary) -> void:
	racer_index = idx
	racer_name = rname
	color_idx = cidx
	is_player = player_flag
	ai_skill = skill
	global_position = start_info["pos"]
	yaw = float(start_info["yaw"])
	rotation.y = yaw
	last_seg = int(start_info["seg"])
	max_seg_seen = 0
	lap = 1
	race_progress = 0.0
	finished = false
	_ai_lane = randf_range(-4.0, 4.0)
	_build_kart_visual()

func _build_kart_visual() -> void:
	_kart_root = Node3D.new()
	add_child(_kart_root)

	_body_pivot = Node3D.new()
	_kart_root.add_child(_body_pivot)

	var pal: Dictionary = TeamColors.palette(color_idx % TeamColors.NAMES.size())
	var main_col: Color = pal["main"]
	var glow_col: Color = pal["glow"]
	var plate_col: Color = pal["plate"]

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = main_col
	body_mat.roughness = 0.30
	body_mat.metallic = 0.32

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = plate_col
	trim_mat.roughness = 0.42
	trim_mat.metallic = 0.22

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.10, 0.11, 0.15)
	dark_mat.roughness = 0.72

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.76, 0.82, 0.90)
	chrome_mat.metallic = 0.75
	chrome_mat.roughness = 0.25

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = glow_col
	rim_mat.emission_enabled = true
	rim_mat.emission = glow_col
	rim_mat.emission_energy_multiplier = 0.95

	# Chassis utama kart (di dalam _body_pivot agar ikut mengayun suspensi)
	var chassis := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(1.56, 0.44, 2.58)
	chassis.mesh = cbox
	chassis.position = Vector3(0, 0.48, 0)
	chassis.material_override = body_mat
	_body_pivot.add_child(chassis)

	# Side pods samping aerodinamis
	for sx in [-0.84, 0.84]:
		var pod := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.28, 0.28, 1.35)
		pod.mesh = pbox
		pod.position = Vector3(sx, 0.44, 0.02)
		pod.material_override = trim_mat
		_body_pivot.add_child(pod)

	# Moncong depan aerodinamis + lampu depan
	var nose := MeshInstance3D.new()
	var nbox := BoxMesh.new()
	nbox.size = Vector3(1.18, 0.32, 0.88)
	nose.mesh = nbox
	nose.position = Vector3(0, 0.40, 1.50)
	nose.material_override = trim_mat
	_body_pivot.add_child(nose)

	# Spoiler belakang
	var wing := MeshInstance3D.new()
	var wbox := BoxMesh.new()
	wbox.size = Vector3(1.78, 0.14, 0.44)
	wing.mesh = wbox
	wing.position = Vector3(0, 1.18, -1.20)
	wing.material_override = rim_mat
	_body_pivot.add_child(wing)
	for sx in [-0.56, 0.56]:
		var strut := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.12, 0.54, 0.18)
		strut.mesh = sbox
		strut.position = Vector3(sx, 0.88, -1.14)
		strut.material_override = dark_mat
		_body_pivot.add_child(strut)

	# 4 Lengan Suspensi & Shock Absorber (terlihat keren menghubungkan chassis ke roda)
	var arm_m := CylinderMesh.new()
	arm_m.top_radius = 0.06
	arm_m.bottom_radius = 0.06
	arm_m.height = 0.52
	arm_m.radial_segments = 8
	for sp in [
		Vector3(-0.78, 0.48, 0.92), Vector3(0.78, 0.48, 0.92),
		Vector3(-0.82, 0.50, -0.88), Vector3(0.82, 0.50, -0.88),
	]:
		var arm := MeshInstance3D.new()
		arm.mesh = arm_m
		arm.position = sp
		arm.rotation.z = 0.42 * signf(sp.x)
		arm.material_override = chrome_mat
		_body_pivot.add_child(arm)

	# 4 Roda menempel di jalan (di _kart_root, terpisah dari _body_pivot) + velg menyala agar putaran terlihat jelas!
	_wheels.clear()
	_front_pivots.clear()
	var tire_m := CylinderMesh.new()
	tire_m.top_radius = 0.39
	tire_m.bottom_radius = 0.39
	tire_m.height = 0.35
	tire_m.radial_segments = 14
	var spoke_m := BoxMesh.new()
	spoke_m.size = Vector3(0.38, 0.46, 0.12)
	var w_positions: Array = [
		Vector3(-0.96, 0.39, 0.94), Vector3(0.96, 0.39, 0.94),
		Vector3(-1.00, 0.41, -0.88), Vector3(1.00, 0.41, -0.88),
	]
	for idx_w in range(w_positions.size()):
		var wp: Vector3 = w_positions[idx_w]
		var piv := Node3D.new()
		piv.position = wp
		_kart_root.add_child(piv)
		if idx_w < 2:
			_front_pivots.append(piv)

		var spin_node := Node3D.new()
		piv.add_child(spin_node)
		var wh := MeshInstance3D.new()
		wh.mesh = tire_m
		wh.rotation.z = PI * 0.5
		wh.material_override = dark_mat
		spin_node.add_child(wh)
		var spk := MeshInstance3D.new()
		spk.mesh = spoke_m
		spk.material_override = rim_mat
		spin_node.add_child(spk)
		_wheels.append(spin_node)

	# Knalpot kembar + api turbo / percikan drift
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color(0.20, 0.92, 1.0)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color(0.20, 0.92, 1.0)
	_spark_mat.emission_energy_multiplier = 2.2
	var fl_m := CylinderMesh.new()
	fl_m.top_radius = 0.02
	fl_m.bottom_radius = 0.18
	fl_m.height = 0.85
	_flame_l = MeshInstance3D.new()
	_flame_l.mesh = fl_m
	_flame_l.rotation.x = -PI * 0.5
	_flame_l.position = Vector3(-0.42, 0.52, -1.70)
	_flame_l.material_override = _spark_mat
	_flame_l.visible = false
	_body_pivot.add_child(_flame_l)

	_flame_r = MeshInstance3D.new()
	_flame_r.mesh = fl_m
	_flame_r.rotation.x = -PI * 0.5
	_flame_r.position = Vector3(0.42, 0.52, -1.70)
	_flame_r.material_override = _spark_mat
	_flame_r.visible = false
	_body_pivot.add_child(_flame_r)

	# Karakter buddy.glb duduk di dalam kokpit (ikut goyang suspensi)
	if BuddyModel != null:
		var buddy := BuddyModel.instantiate()
		buddy.scale = Vector3(0.76, 0.76, 0.76)
		buddy.position = Vector3(0, 0.56, -0.05)
		buddy.rotation.y = PI
		_apply_team_mats(buddy, main_col, plate_col, glow_col)
		_body_pivot.add_child(buddy)

	# Gelembung perisai energi
	_shield_mesh = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.65
	sph.height = 3.3
	sph.radial_segments = 14
	sph.rings = 10
	_shield_mesh.mesh = sph
	_shield_mesh.position = Vector3(0, 1.0, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.22, 0.90, 1.0, 0.30)
	smat.emission_enabled = true
	smat.emission = Color(0.22, 0.90, 1.0)
	smat.emission_energy_multiplier = 1.1
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mesh.material_override = smat
	_shield_mesh.visible = false
	_body_pivot.add_child(_shield_mesh)

	if not is_player:
		var lbl := Label3D.new()
		lbl.text = racer_name
		lbl.position = Vector3(0, 2.38, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 34
		lbl.outline_size = 7
		lbl.modulate = glow_col
		add_child(lbl)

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

func trigger_hop() -> void:
	if hop_y <= 0.05:
		hop_vy = 5.6
		_susp_vy += 1.4

func start_drift(steer: float) -> void:
	if is_drifting or speed < 14.0 or spin_timer > 0.0:
		return
	trigger_hop()
	if absf(steer) > 0.12:
		is_drifting = true
		drift_dir = signf(steer)
		drift_charge = 0.0

func release_drift() -> int:
	if not is_drifting:
		return 0
	is_drifting = false
	var tier: int = 0
	if drift_charge >= 2.1:
		tier = 3
		apply_boost(1.75)
	elif drift_charge >= 1.25:
		tier = 2
		apply_boost(1.15)
	elif drift_charge >= 0.55:
		tier = 1
		apply_boost(0.65)
	drift_charge = 0.0
	drift_dir = 0.0
	return tier

func apply_boost(duration: float) -> void:
	boost_timer = maxf(boost_timer, duration)
	_susp_vy -= 2.2   # Kompresi suspensi belakang saat turbo aktif!

func apply_hit() -> bool:
	if shield_timer > 0.0:
		shield_timer = 0.0
		return false
	if spin_timer > 0.0:
		return false
	spin_timer = 1.15
	speed *= 0.25
	is_drifting = false
	drift_charge = 0.0
	_susp_vy -= 3.2
	return true

func step_racer(delta: float, track: Node3D, race_active: bool, total_laps: int, race_time: float, player_steer: float, player_gas: bool, player_brake: bool, player_drift_held: bool, leader_progress: float, race_mode: Node3D) -> void:
	if _pad_cd > 0.0:
		_pad_cd = maxf(0.0, _pad_cd - delta)
	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
	if shield_timer > 0.0:
		shield_timer = maxf(0.0, shield_timer - delta)
	if _shield_mesh != null:
		_shield_mesh.visible = shield_timer > 0.0
		if _shield_mesh.visible:
			_shield_mesh.rotation.y += delta * 2.5

	# Animasi hop + hentakan suspensi saat mendarat
	if hop_y > 0.0 or hop_vy > 0.0:
		_was_in_air = true
		hop_vy -= 24.0 * delta
		hop_y = maxf(0.0, hop_y + hop_vy * delta)
		if hop_y <= 0.0:
			hop_vy = 0.0
			if _was_in_air:
				_was_in_air = false
				_susp_vy -= 3.4   # Hentakan pegas saat mendarat dari hop!

	if not race_active:
		_last_throttle = 0.0
		_last_braking = false
		_update_visuals(delta)
		return

	var proj: Dictionary = track.project_position(global_position, last_seg)
	var cur_seg: int = int(proj["seg"])
	var lat: float = float(proj["lateral"])
	var track_n: int = track.points.size()
	_is_offroad = absf(lat) > track.ROAD_HALF_WIDTH + 0.6

	if cur_seg > int(track_n * 0.35) and cur_seg < int(track_n * 0.75):
		max_seg_seen = maxi(max_seg_seen, cur_seg)
	if last_seg > int(track_n * 0.80) and cur_seg < int(track_n * 0.20) and max_seg_seen > int(track_n * 0.45):
		lap += 1
		max_seg_seen = 0
		if lap > total_laps and not finished:
			finished = true
			finish_time = race_time
			if race_mode != null and race_mode.has_method("on_racer_finished"):
				race_mode.on_racer_finished(self)
	last_seg = cur_seg
	race_progress = float(lap - 1) + float(cur_seg) / float(track_n)

	if spin_timer > 0.0:
		spin_timer = maxf(0.0, spin_timer - delta)
		speed = maxf(0.0, speed - BRAKE_DECEL * delta)
		_kart_root.rotation.y += delta * 12.0
		global_position += Vector3(sin(yaw), 0.0, cos(yaw)) * speed * delta
		_update_visuals(delta)
		return
	else:
		_kart_root.rotation.y = lerpf(_kart_root.rotation.y, 0.0, 10.0 * delta)

	var throttle: float = 1.0
	var braking: bool = false
	var want_steer: float = 0.0
	if is_player and not finished:
		want_steer = clampf(player_steer, -1.0, 1.0)
		throttle = 1.0 if (player_gas or boost_timer > 0.0) else 0.0
		braking = player_brake
		if player_drift_held:
			if not is_drifting and absf(want_steer) > 0.14 and speed > 12.0:
				start_drift(want_steer)
		elif is_drifting:
			var tier: int = release_drift()
			if tier > 0 and race_mode != null and race_mode.has_method("on_player_drift_boost"):
				race_mode.on_player_drift_boost(tier)
	else:
		var look_seg: int = (cur_seg + 6) % track_n
		var target_pt: Vector3 = track.points[look_seg] + track.rights[look_seg] * _ai_lane
		var to_t: Vector3 = target_pt - global_position
		var desired_yaw: float = atan2(to_t.x, to_t.z)
		var angle_diff: float = wrapf(desired_yaw - yaw, -PI, PI)
		want_steer = clampf(angle_diff * 2.2, -1.0, 1.0)
		if absf(angle_diff) > 0.42 and speed > 18.0:
			if not is_drifting:
				start_drift(signf(angle_diff))
		elif is_drifting and drift_charge > 0.9:
			release_drift()
		if held_item != "":
			_ai_item_cd -= delta
			if _ai_item_cd <= 0.0:
				_ai_item_cd = randf_range(1.6, 3.4)
				if race_mode != null and race_mode.has_method("use_racer_item"):
					race_mode.use_racer_item(self)

	_last_throttle = throttle
	_last_braking = braking
	# Lerp kemudi lebih halus agar belok tidak patah/terlalu sensitif
	steer_input = lerpf(steer_input, want_steer, 6.2 * delta)

	var target_max: float = MAX_SPEED
	if not is_player:
		var rubber: float = clampf((leader_progress - race_progress) * 0.28, -0.08, 0.10)
		target_max = MAX_SPEED * (ai_skill + rubber)
	if _is_offroad and boost_timer <= 0.0:
		target_max *= 0.64
	if boost_timer > 0.0:
		target_max += BOOST_BONUS

	var accel_rate: float = ACCEL * (1.8 if boost_timer > 0.0 else 1.0)
	if braking:
		if speed > 1.0:
			speed = maxf(0.0, speed - BRAKE_DECEL * 1.35 * delta)
		else:
			speed = maxf(-10.0, speed - 18.0 * delta)
	elif throttle > 0.0:
		if speed < target_max:
			speed = minf(target_max, speed + accel_rate * throttle * delta)
		else:
			speed = maxf(target_max, speed - 18.0 * delta)
	else:
		if speed > 0.0:
			speed = maxf(0.0, speed - 14.0 * delta)
		elif speed < 0.0:
			speed = minf(0.0, speed + 18.0 * delta)

	var spd_factor: float = clampf(absf(speed) / 11.0, 0.18, 1.0)
	var rev_sign: float = -1.0 if speed < -0.5 else 1.0
	if is_drifting and speed > 8.0:
		drift_charge = minf(3.0, drift_charge + delta)
		var drift_steer: float = drift_dir * 0.62 + steer_input * 0.52
		yaw += drift_steer * TURN_RATE * DRIFT_TURN_BONUS * spd_factor * delta
	else:
		if is_drifting and speed <= 8.0:
			is_drifting = false
			drift_charge = 0.0
		yaw += steer_input * TURN_RATE * spd_factor * rev_sign * delta

	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	global_position += fwd * speed * delta

	var new_proj: Dictionary = track.project_position(global_position, cur_seg)
	var new_lat: float = float(new_proj["lateral"])
	if absf(new_lat) > track.OFFROAD_LIMIT:
		var clamped_lat: float = signf(new_lat) * track.OFFROAD_LIMIT
		var rgt: Vector3 = new_proj["right"]
		var ctr: Vector3 = new_proj["center"]
		global_position.x = ctr.x + rgt.x * clamped_lat
		global_position.z = ctr.z + rgt.z * clamped_lat
		speed *= 0.88
		_susp_vy -= 1.8

	if _pad_cd <= 0.0:
		for bp in track.boost_pads:
			var bpos: Vector3 = bp["pos"]
			if Vector2(global_position.x - bpos.x, global_position.z - bpos.z).length() < float(bp["radius"]):
				apply_boost(1.45)
				_pad_cd = 1.0
				if is_player and race_mode != null and race_mode.has_method("on_player_pad_boost"):
					race_mode.on_player_pad_boost()
				break

	if held_item == "":
		for ib in track.item_boxes:
			if float(ib["cooldown"]) > 0.0:
				continue
			var ipos: Vector3 = ib["pos"]
			if Vector2(global_position.x - ipos.x, global_position.z - ipos.z).length() < 2.2:
				ib["cooldown"] = 5.0
				var ib_node: Node3D = ib["node"]
				if ib_node != null and is_instance_valid(ib_node):
					ib_node.visible = false
				var pool: Array = ["turbo", "missile", "triple_missile", "shield", "bomb", "shockwave"]
				held_item = String(pool[randi() % pool.size()])
				if is_player and race_mode != null and race_mode.has_method("on_player_got_item"):
					race_mode.on_player_got_item(held_item)
				break

	rotation.y = yaw
	global_position.y = 0.14 + hop_y
	_update_visuals(delta)

func _update_visuals(delta: float) -> void:
	# 1. Putar ke-4 roda + belokkan 2 roda depan sesuai arah kemudi
	for wh in _wheels:
		(wh as Node3D).rotation.x += speed * delta * 1.15
	var wheel_turn: float = clampf(steer_input * 0.42, -0.45, 0.45)
	for fp in _front_pivots:
		(fp as Node3D).rotation.y = lerpf((fp as Node3D).rotation.y, wheel_turn, 12.0 * delta)

	# 2. Fisika Suspensi Pegas-Damper (Body Roll + Pitch Squat/Dive + Road Ripple Bounce)
	var spd_ratio: float = clampf(absf(speed) / MAX_SPEED, 0.0, 1.35)
	_road_t += delta * (4.5 + absf(speed) * 0.55)
	var bump_amp: float = (0.095 if _is_offroad else 0.032) * spd_ratio + 0.010
	var target_y: float = sin(_road_t * 2.1) * bump_amp + cos(_road_t * 3.7) * bump_amp * 0.45
	if boost_timer > 0.0:
		target_y -= 0.04   # Sedikit merendah aerodinamis saat ngebut turbo

	# Persamaan pegas teredam: F = k*(target - y) - c*v
	var spring_acc: float = (target_y - _susp_y) * 95.0 - _susp_vy * 11.5
	_susp_vy += spring_acc * delta
	_susp_y = clampf(_susp_y + _susp_vy * delta, -0.22, 0.22)

	# Pitch: moncong sedikit terangkat saat gas/turbo, menukik saat mengerem
	var target_pitch: float = 0.0
	if _last_braking and speed > 3.0:
		target_pitch = 0.13 * spd_ratio
	elif boost_timer > 0.0:
		target_pitch = -0.14
	elif _last_throttle > 0.0 and speed < MAX_SPEED * 0.92:
		target_pitch = -0.075
	_pitch_ang = lerpf(_pitch_ang, target_pitch, 8.0 * delta)

	# Roll: bodi miring keluar tikungan (body roll nyata) + ekstra miring saat drift!
	var lat_g: float = steer_input * (0.20 if is_drifting else 0.14) * maxf(0.35, spd_ratio)
	_roll_ang = lerpf(_roll_ang, -lat_g, 7.5 * delta)

	if _body_pivot != null:
		_body_pivot.position.y = _susp_y
		_body_pivot.rotation.x = _pitch_ang
		_body_pivot.rotation.z = _roll_ang

	var target_visual_yaw: float = drift_dir * 0.32 if is_drifting else 0.0
	if spin_timer <= 0.0:
		_kart_root.rotation.y = lerpf(_kart_root.rotation.y, target_visual_yaw, 9.0 * delta)

	# 3. Efek Api Knalpot Turbo & Percikan Drift
	var show_fx: bool = (boost_timer > 0.0) or (is_drifting and drift_charge > 0.35)
	_flame_l.visible = show_fx
	_flame_r.visible = show_fx
	if show_fx and _spark_mat != null:
		var fx_col: Color = Color(0.20, 0.94, 1.0)
		if boost_timer > 0.0 or drift_charge >= 2.1:
			fx_col = Color(0.95, 0.28, 1.0)
		elif drift_charge >= 1.25:
			fx_col = Color(1.0, 0.56, 0.12)
		_spark_mat.albedo_color = fx_col
		_spark_mat.emission = fx_col
		var sc: float = 1.35 if boost_timer > 0.0 else (0.7 + drift_charge * 0.3)
		_flame_l.scale = Vector3(1.0, sc, 1.0)
		_flame_r.scale = Vector3(1.0, sc, 1.0)
