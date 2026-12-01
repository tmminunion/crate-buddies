extends Node3D
# BossRaidController.gd — Kontroler modular untuk BOSS RAID (Co-op 4v1 Mega Titan, 3 Fase).

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const BossRaidAiHelper = preload("res://modes/bossraid/BossRaidAiHelper.gd")

const MATCH_DURATION_SEC: float = 180.0

var main_node: Node = null
var boss_unit: Node3D = null
var boss_max_hp: float = 3600.0
var match_timer: float = MATCH_DURATION_SEC
var elapsed_sec: float = 0.0
var _phase: int = 1
var _ended: bool = false

# Boss attack timers & visuals
var _quake_cd: float = 4.5
var _quake_telegraph: float = 0.0
var _quake_ring: MeshInstance3D = null

var _laser_node: Node3D = null
var _laser_angle: float = 0.0
var _laser_hit_cd: float = 0.0

var _meteor_cd: float = 3.5
var _meteors: Array = []   # [{pos, timer, node}]

# Gerakan aktif Mega Titan + Dash Charge Slam + Tembakan Plasma Boss
var _boss_step_t: float = 0.0
var _charge_cd: float = 6.5
var _charge_windup: float = 0.0
var _charge_active: float = 0.0
var _charge_dir: Vector3 = Vector3.ZERO
var _volley_cd: float = 2.4
var _boss_orbs: Array = []   # [{pos, vel, life, node}]

# HUD
var _hud_layer: CanvasLayer = null
var _hp_bar: ProgressBar = null
var _phase_lbl: Label = null
var _timer_lbl: Label = null

func setup(main_ref: Node, options: Dictionary) -> void:
	main_node = main_ref
	var diff: String = String(options.get("diff", "normal"))
	boss_max_hp = 2400.0 if diff == "easy" else (5000.0 if diff == "hard" else 3600.0)
	match_timer = MATCH_DURATION_SEC
	elapsed_sec = 0.0
	_phase = 1
	_ended = false
	_meteors.clear()

	# Matikan tim lawan 1, 2, 3 agar arena murni 4v1 Boss Raid
	if main_node != null:
		main_node.team_alive[1] = false
		main_node.team_alive[2] = false
		main_node.team_alive[3] = false
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u):
			continue
		if int(u.team) != 0:
			u.is_dead = true
			u.queue_free()
		else:
			if u.has_method("equip_weapon"):
				u.equip_weapon("heavy")

	_spawn_mega_titan()
	_build_attack_visuals()
	_build_hud()
	_update_hud()

	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("👹 MEGA TITAN MUNCUL! KALAHKAN BOSS SEBELUM 3 MENIT!")

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return BossRaidAiHelper.decide_target(self, unit)

func on_unit_spawned(unit: Node3D) -> void:
	if unit != null and is_instance_valid(unit) and int(unit.team) == 0 and unit.has_method("equip_weapon"):
		unit.equip_weapon("heavy")

func _spawn_mega_titan() -> void:
	if main_node == null:
		return
	var gy: float = main_node.get_ground_height(0.0, 0.0) if main_node.has_method("get_ground_height") else 0.0
	boss_unit = main_node.spawn_unit(1, Vector3(0.0, gy, 0.0), false, "soldier")
	boss_unit.scale = Vector3(2.7, 2.7, 2.7)
	boss_unit.max_hp = boss_max_hp
	boss_unit.hp = boss_max_hp
	if boss_unit.has_method("equip_weapon"):
		boss_unit.equip_weapon("bazooka")

	# Reaktor inti bercahaya + tanduk mahkota Boss
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.9
	core.mesh = sm
	core.position = Vector3(0.0, 1.55, 0.45)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.25, 0.12)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.30, 0.08)
	cmat.emission_energy_multiplier = 3.2
	core.material_override = cmat
	boss_unit.add_child(core)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.05
	ring.mesh = tm
	ring.rotation_degrees.x = 90.0
	ring.position = Vector3(0.0, 0.15, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.18, 0.14)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.18, 0.14)
	rmat.emission_energy_multiplier = 2.6
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	boss_unit.add_child(ring)

func _build_attack_visuals() -> void:
	# Cincin telegraph Shockwave Quake
	_quake_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 12.8
	tm.outer_radius = 13.8
	tm.rings = 16
	tm.ring_segments = 48
	_quake_ring.mesh = tm
	_quake_ring.rotation_degrees.x = 90.0
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color(1.0, 0.22, 0.10, 0.88)
	qmat.emission_enabled = true
	qmat.emission = Color(1.0, 0.24, 0.08)
	qmat.emission_energy_multiplier = 3.0
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_quake_ring.material_override = qmat
	_quake_ring.visible = false
	add_child(_quake_ring)

	# Laser Sweep Fase 2+
	_laser_node = Node3D.new()
	_laser_node.visible = false
	add_child(_laser_node)
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 0.75, 25.0)
	beam.mesh = bm
	beam.position = Vector3(0.0, 1.4, 12.5)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1.0, 0.12, 0.36)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.12, 0.36)
	lmat.emission_energy_multiplier = 3.5
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = lmat
	_laser_node.add_child(beam)

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	elapsed_sec += delta
	match_timer = maxf(0.0, match_timer - delta)

	if boss_unit == null or not is_instance_valid(boss_unit) or boss_unit.is_dead or boss_unit.hp <= 0.0:
		_trigger_victory(true)
		return

	# Cek perpindahan fase
	var hp_ratio: float = clampf(boss_unit.hp / maxf(1.0, boss_max_hp), 0.0, 1.0)
	var new_phase: int = 3 if hp_ratio < 0.34 else (2 if hp_ratio < 0.67 else 1)
	if new_phase != _phase:
		_phase = new_phase
		if main_node.has_method("show_banner"):
			var msg: String = "🔥 BOSS FASE 2: LASER SAPU AKTIF!" if _phase == 2 else "☄️ BOSS FASE 3: HUJAN ROKET METEOR!"
			main_node.show_banner(msg)
		if main_node.has_method("add_camera_shake"):
			main_node.add_camera_shake(0.55)

	# Pastikan amunisi Boss & skuad Raid tidak habis selama pertarungan panjang
	boss_unit.ammo = 8
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
			if String(u.weapon) == "none" and u.has_method("equip_weapon"):
				u.equip_weapon("heavy")
			elif int(u.ammo) <= 2:
				u.ammo = 14

	# Gerakan aktif Mega Titan (mengejar skuad, Dash-Charge Slam, dan tembakan plasma)
	_update_boss_locomotion(delta)
	_update_boss_volley(delta)
	# Serangan Fase 1+: Shockwave Quake
	_update_quake(delta)
	# Serangan Fase 2+: Rotating Laser Sweep
	if _phase >= 2:
		_update_laser(delta)
	# Serangan Fase 3: Meteor Rocket Rain
	if _phase >= 3:
		_update_meteors(delta)

	_update_hud()
	if match_timer <= 0.0:
		_trigger_victory(false)


func _nearest_squad_unit() -> Node3D:
	var best: Node3D = null
	var best_d: float = 9999.0
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
			var d: float = boss_unit.global_position.distance_to(u.global_position)
			if d < best_d:
				best_d = d
				best = u
	return best

func _update_boss_locomotion(delta: float) -> void:
	_boss_step_t += delta
	var tgt: Node3D = _nearest_squad_unit()
	if tgt == null:
		return
	var to_t: Vector3 = tgt.global_position - boss_unit.global_position
	to_t.y = 0.0
	var dist: float = to_t.length()
	var dir: Vector3 = to_t.normalized() if dist > 0.1 else Vector3(0, 0, 1)

	# Putar badan Boss menghadap target
	boss_unit.rotation.y = lerp_angle(boss_unit.rotation.y, atan2(dir.x, dir.z), clampf(delta * 5.0, 0.0, 1.0))

	# Siklus Dash-Charge Slam (ancaman dinamis yang memaksa pemain menghindar!)
	if _charge_active > 0.0:
		_charge_active -= delta
		var next_p: Vector3 = boss_unit.global_position + _charge_dir * (21.0 * delta)
		next_p.x = clampf(next_p.x, -36.0, 36.0)
		next_p.z = clampf(next_p.z, -36.0, 36.0)
		next_p.y = main_node.get_ground_height(next_p.x, next_p.z) if main_node.has_method("get_ground_height") else 0.0
		boss_unit.global_position = next_p
		# Tabrakan Dash menghantam skuad di jalurnya
		for u in get_tree().get_nodes_in_group("units"):
			if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
				if u.global_position.distance_to(boss_unit.global_position) < 4.5:
					u.take_damage(32.0, _charge_dir * 14.0, 1)
					_charge_active = 0.0
					if main_node.has_method("add_camera_shake"):
						main_node.add_camera_shake(0.55)
					break
		return

	if _charge_windup > 0.0:
		_charge_windup -= delta
		_charge_dir = dir
		if _charge_windup <= 0.0:
			_charge_active = 0.85
			if main_node.has_method("play_sfx"):
				main_node.play_sfx("explosion", 0.65)
		return

	_charge_cd -= delta
	if _charge_cd <= 0.0 and dist > 7.0:
		_charge_cd = 7.5 if _phase == 1 else (6.0 if _phase == 2 else 4.8)
		_charge_windup = 0.85
		_charge_dir = dir
		if main_node.has_method("show_banner"):
			main_node.show_banner("⚠️ MEGA TITAN BERSIAP MENERJANG! HINDAR!")
		return

	# Jalan mengejar skuad dengan langkah menghentak (makin cepat tiap fase)
	var spd: float = 6.4 if _phase == 1 else (7.8 if _phase == 2 else 9.2)
	if dist > 5.0:
		var mp: Vector3 = boss_unit.global_position + dir * (spd * delta)
		mp.x = clampf(mp.x, -36.0, 36.0)
		mp.z = clampf(mp.z, -36.0, 36.0)
		var gy: float = main_node.get_ground_height(mp.x, mp.z) if main_node.has_method("get_ground_height") else 0.0
		mp.y = gy + absf(sin(_boss_step_t * 6.0)) * 0.45
		boss_unit.global_position = mp

func _update_boss_volley(delta: float) -> void:
	_volley_cd -= delta
	if _volley_cd <= 0.0:
		_volley_cd = 2.6 if _phase == 1 else (2.0 if _phase == 2 else 1.5)
		var tgt: Node3D = _nearest_squad_unit()
		if tgt != null:
			var base_dir: Vector3 = tgt.global_position - boss_unit.global_position
			base_dir.y = 0.0
			if base_dir.length_squared() > 0.01:
				base_dir = base_dir.normalized()
				var spread: Array = [0.0] if _phase == 1 else ([-0.22, 0.0, 0.22] if _phase == 2 else [-0.30, -0.10, 0.10, 0.30])
				for a in spread:
					var d: Vector3 = base_dir.rotated(Vector3.UP, float(a))
					var orb := MeshInstance3D.new()
					var sm := SphereMesh.new(); sm.radius = 0.55; sm.height = 1.1
					orb.mesh = sm
					var mat := StandardMaterial3D.new()
					mat.albedo_color = Color(1.0, 0.30, 0.12); mat.emission_enabled = true
					mat.emission = Color(1.0, 0.24, 0.06); mat.emission_energy_multiplier = 3.2
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					orb.material_override = mat
					var sp: Vector3 = boss_unit.global_position + Vector3(0, 2.2, 0) + d * 2.2
					orb.global_position = sp
					add_child(orb)
					_boss_orbs.append({"pos": sp, "vel": d * 20.0, "life": 2.4, "node": orb})

	for i in range(_boss_orbs.size() - 1, -1, -1):
		var o: Dictionary = _boss_orbs[i]
		o["life"] = float(o["life"]) - delta
		var p: Vector3 = (o["pos"] as Vector3) + (o["vel"] as Vector3) * delta
		o["pos"] = p
		var nd: Node3D = o["node"]
		if is_instance_valid(nd):
			nd.global_position = p
		var hit: bool = false
		for u in get_tree().get_nodes_in_group("units"):
			if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
				if Vector2(u.global_position.x - p.x, u.global_position.z - p.z).length() < 1.65:
					u.take_damage(20.0, (o["vel"] as Vector3).normalized() * 5.0, 1)
					hit = true
					break
		if hit or float(o["life"]) <= 0.0:
			if is_instance_valid(nd):
				nd.queue_free()
			_boss_orbs.remove_at(i)

func _update_quake(delta: float) -> void:
	if _quake_telegraph > 0.0:
		_quake_telegraph -= delta
		_quake_ring.global_position = boss_unit.global_position + Vector3(0.0, 0.35, 0.0)
		_quake_ring.visible = true
		if _quake_telegraph <= 0.0:
			_quake_ring.visible = false
			if main_node.has_method("add_camera_shake"):
				main_node.add_camera_shake(0.5)
			if main_node.has_method("play_sfx"):
				main_node.play_sfx("explosion", 0.85)
			for u in get_tree().get_nodes_in_group("units"):
				if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
					var d: float = u.global_position.distance_to(boss_unit.global_position)
					if d <= 14.0:
						var push: Vector3 = (u.global_position - boss_unit.global_position).normalized() * 11.0
						u.take_damage(34.0, push, 1)
	else:
		_quake_cd -= delta
		if _quake_cd <= 0.0:
			_quake_cd = 6.0 if _phase == 1 else 5.0
			_quake_telegraph = 1.25

func _update_laser(delta: float) -> void:
	_laser_node.visible = true
	_laser_node.global_position = boss_unit.global_position
	_laser_angle += delta * (0.75 if _phase == 2 else 1.05)
	_laser_node.rotation.y = _laser_angle
	_laser_hit_cd = maxf(0.0, _laser_hit_cd - delta)
	if _laser_hit_cd > 0.0:
		return
	var fwd := Vector3(sin(_laser_angle), 0.0, cos(_laser_angle))
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
			var rel: Vector3 = u.global_position - boss_unit.global_position
			rel.y = 0.0
			var proj: float = rel.dot(fwd)
			if proj > 2.0 and proj < 25.0:
				var perp: float = (rel - fwd * proj).length()
				if perp < 1.55:
					u.take_damage(22.0, fwd * 6.0, 1)
					_laser_hit_cd = 0.45
					break

func _update_meteors(delta: float) -> void:
	_meteor_cd -= delta
	if _meteor_cd <= 0.0:
		_meteor_cd = 3.8
		var targets: Array = []
		for u in get_tree().get_nodes_in_group("units"):
			if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
				targets.append(u.global_position)
		for i in range(mini(3, targets.size())):
			var mp: Vector3 = targets[i]
			var mnode := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 3.8
			tm.outer_radius = 4.6
			mnode.mesh = tm
			mnode.rotation_degrees.x = 90.0
			mnode.global_position = mp + Vector3(0.0, 0.35, 0.0)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(1.0, 0.35, 0.08)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.25, 0.05)
			mat.emission_energy_multiplier = 3.2
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mnode.material_override = mat
			add_child(mnode)
			_meteors.append({"pos": mp, "timer": 1.35, "node": mnode})

	for i in range(_meteors.size() - 1, -1, -1):
		var m: Dictionary = _meteors[i]
		m["timer"] = float(m["timer"]) - delta
		if float(m["timer"]) <= 0.0:
			var mp: Vector3 = m["pos"]
			var mn: Node3D = m["node"]
			if is_instance_valid(mn):
				mn.queue_free()
			_meteors.remove_at(i)
			if main_node.has_method("play_sfx"):
				main_node.play_sfx("explosion", 0.7)
			for u in get_tree().get_nodes_in_group("units"):
				if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
					if u.global_position.distance_to(mp) <= 5.0:
						u.take_damage(42.0, Vector3(0, 4.0, 0), 1)

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)

	var root := VBoxContainer.new()
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.anchor_top = 0.0
	root.offset_left = -260
	root.offset_right = 260
	root.offset_top = 12
	root.offset_bottom = 98
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 5)
	_hud_layer.add_child(root)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hb)

	_phase_lbl = UiTheme.label("👹 MEGA TITAN · FASE 1", 16, Color(1.0, 0.42, 0.24), 5)
	_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_phase_lbl)

	_timer_lbl = UiTheme.label("03:00", 16, UiTheme.COL_GOLD, 5)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(460, 22)
	_hp_bar.max_value = boss_max_hp
	_hp_bar.value = boss_max_hp
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hp_bar)

func _update_hud() -> void:
	var cur_hp: float = boss_unit.hp if (boss_unit != null and is_instance_valid(boss_unit)) else 0.0
	if _hp_bar != null:
		_hp_bar.value = maxf(0.0, cur_hp)
	if _phase_lbl != null:
		_phase_lbl.text = "👹 MEGA TITAN · FASE %d (%d/%d HP)" % [_phase, int(ceilf(maxf(0.0, cur_hp))), int(boss_max_hp)]
	if _timer_lbl != null:
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]

func _trigger_victory(player_won: bool) -> void:
	if _ended:
		return
	_ended = true
	var stars: String = "★★★" if elapsed_sec <= 75.0 else ("★★☆" if elapsed_sec <= 125.0 else "★☆☆")
	var title: String = "MEGA TITAN TUMBANG! %s (%ds)" % [stars, int(elapsed_sec)] if player_won else "WAKTU HABIS! MEGA TITAN KABUR!"
	if player_won and main_node != null:
		VictoryShowcase.launch(main_node, TeamColors.palette(int(main_node.team_color_idx[0]))["main"], UiTheme.COL_GOLD, 4)
	if main_node != null and "stats" in main_node:
		if player_won:
			main_node.stats.add("boss_kills")
		main_node.stats.mode_result(1 if player_won else 0, {"elapsed_sec": int(elapsed_sec), "stars": stars})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
