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
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
