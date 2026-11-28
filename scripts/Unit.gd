extends CharacterBody3D

const ProjectileScript = preload("res://scripts/Projectile.gd")

var team: int = 0 # 0 = Blue (Player), 1 = Red (Enemy)
var is_player_controlled: bool = false
var is_dead: bool = false
var is_tank: bool = false

var max_hp: float = 100.0
var hp: float = 100.0
var move_speed: float = 8.2

var weapon: String = "none" # none, pistol, bazooka, heavy, tank
var ammo: int = 0
var fire_cooldown: float = 0.0
var carried_crate: Node3D = null

var _facing: Vector3 = Vector3.FORWARD
var _knockback: Vector3 = Vector3.ZERO
var _ai_timer: float = 0.0
var _ai_wander_dir: Vector3 = Vector3.ZERO
var _bob_phase: float = 0.0

var _body_root: Node3D
var _soldier_group: Node3D
var _tank_group: Node3D
var _weapon_mesh: MeshInstance3D
var _select_ring: MeshInstance3D
var _hp_bar_fill: MeshInstance3D

func _ready() -> void:
	add_to_group("units")
	_build_visual()
	_update_visual_state()

func _build_visual() -> void:
	var col_shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.6
	col_shape.shape = cap
	col_shape.position = Vector3(0, 0.8, 0)
	add_child(col_shape)

	_body_root = Node3D.new()
	add_child(_body_root)

	_soldier_group = Node3D.new()
	_body_root.add_child(_soldier_group)

	var team_col := Color(0.15, 0.55, 1.0) if team == 0 else Color(0.95, 0.22, 0.22)
	var accent_col := Color(0.95, 0.85, 0.2) if team == 0 else Color(0.18, 0.18, 0.22)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = team_col
	body_mat.roughness = 0.45

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.12, 0.14, 0.18)

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.96, 0.96, 0.98)

	var torso := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.48
	tm.bottom_radius = 0.52
	tm.height = 1.15
	torso.mesh = tm
	torso.position = Vector3(0, 0.8, 0)
	torso.material_override = body_mat
	_soldier_group.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.48
	hm.height = 0.92
	head.mesh = hm
	head.position = Vector3(0, 1.38, 0)
	head.material_override = body_mat
	_soldier_group.add_child(head)

	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.62, 0.24, 0.18)
	visor.mesh = vm
	visor.position = Vector3(0, 1.38, -0.42)
	visor.material_override = dark_mat
	_soldier_group.add_child(visor)

	for ex in [-0.15, 0.15]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.06
		em.height = 0.12
		eye.mesh = em
		eye.position = Vector3(ex, 1.39, -0.51)
		eye.material_override = visor_mat
		_soldier_group.add_child(eye)

	var belt := MeshInstance3D.new()
	var blm := CylinderMesh.new()
	blm.top_radius = 0.53
	blm.bottom_radius = 0.53
	blm.height = 0.16
	belt.mesh = blm
	belt.position = Vector3(0, 0.68, 0)
	var belt_mat := StandardMaterial3D.new()
	belt_mat.albedo_color = accent_col
	belt.material_override = belt_mat
	_soldier_group.add_child(belt)

	for fx in [-0.22, 0.22]:
		var foot := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.28, 0.22, 0.42)
		foot.mesh = fm
		foot.position = Vector3(fx, 0.12, -0.05)
		foot.material_override = dark_mat
		_soldier_group.add_child(foot)

	_weapon_mesh = MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.24, 0.24, 1.05)
	_weapon_mesh.mesh = wm
	_weapon_mesh.position = Vector3(0.58, 0.95, -0.35)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.92, 0.18, 0.15)
	_weapon_mesh.material_override = wmat
	_weapon_mesh.visible = false
	_soldier_group.add_child(_weapon_mesh)

	# Mini Tank 3D Vehicle Mesh
	_tank_group = Node3D.new()
	_tank_group.visible = false
	_body_root.add_child(_tank_group)

	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = team_col.darkened(0.15)
	hull_mat.metallic = 0.35
	hull_mat.roughness = 0.4

	var tread_mat := StandardMaterial3D.new()
	tread_mat.albedo_color = Color(0.14, 0.15, 0.18)
	tread_mat.roughness = 0.85

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.98, 0.8, 0.18)
	gold_mat.metallic = 0.5

	for tx in [-0.88, 0.88]:
		var tread := MeshInstance3D.new()
		var trb := BoxMesh.new()
		trb.size = Vector3(0.42, 0.55, 2.25)
		tread.mesh = trb
		tread.position = Vector3(tx, 0.28, 0)
		tread.material_override = tread_mat
		_tank_group.add_child(tread)

	var hull := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(1.55, 0.68, 2.05)
	hull.mesh = hb
	hull.position = Vector3(0, 0.56, 0)
	hull.material_override = hull_mat
	_tank_group.add_child(hull)

	var turret := MeshInstance3D.new()
	var turm := CylinderMesh.new()
	turm.top_radius = 0.62
	turm.bottom_radius = 0.72
	turm.height = 0.55
	turret.mesh = turm
	turret.position = Vector3(0, 1.15, 0.05)
	turret.material_override = body_mat
	_tank_group.add_child(turret)

	var barrel := MeshInstance3D.new()
	var barm := CylinderMesh.new()
	barm.top_radius = 0.14
	barm.bottom_radius = 0.18
	barm.height = 1.65
	barrel.mesh = barm
	barrel.rotation.x = PI * 0.5
	barrel.position = Vector3(0, 1.18, -1.1)
	barrel.material_override = dark_mat
	_tank_group.add_child(barrel)

	var muzzle := MeshInstance3D.new()
	var mzm := CylinderMesh.new()
	mzm.top_radius = 0.2
	mzm.bottom_radius = 0.2
	mzm.height = 0.22
	muzzle.mesh = mzm
	muzzle.rotation.x = PI * 0.5
	muzzle.position = Vector3(0, 1.18, -1.9)
	muzzle.material_override = gold_mat
	_tank_group.add_child(muzzle)

	_select_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.62
	ring.outer_radius = 0.82
	_select_ring.mesh = ring
	_select_ring.position = Vector3(0, 0.06, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.0, 0.95, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.0, 0.95, 1.0)
	rmat.emission_energy_multiplier = 1.6
	_select_ring.material_override = rmat
	add_child(_select_ring)

	var hp_bg := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(1.2, 0.13, 0.08)
	hp_bg.mesh = bgm
	hp_bg.position = Vector3(0, 2.35, 0)
	hp_bg.material_override = dark_mat
	add_child(hp_bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.14, 0.15, 0.1)
	_hp_bar_fill.mesh = fbm
	_hp_bar_fill.position = Vector3(0, 2.35, 0)
	var hp_mat := StandardMaterial3D.new()
	hp_mat.albedo_color = Color(0.15, 0.95, 0.45) if team == 0 else Color(1.0, 0.3, 0.25)
	hp_mat.emission_enabled = true
	hp_mat.emission = hp_mat.albedo_color
	hp_mat.emission_energy_multiplier = 0.8
	_hp_bar_fill.material_override = hp_mat
	add_child(_hp_bar_fill)

func equip_weapon(kind: String) -> void:
	weapon = kind
	is_tank = (kind == "tank")
	if kind == "pistol":
		ammo = 18
		max_hp = maxf(max_hp, 100.0)
	elif kind == "bazooka":
		ammo = 8
	elif kind == "heavy":
		ammo = 14
		max_hp = 150.0
		hp = max_hp
	elif kind == "tank":
		ammo = 12
		max_hp = 260.0
		hp = max_hp
		if carried_crate != null and is_instance_valid(carried_crate):
			carried_crate.drop_or_throw(global_position + Vector3(0, 1.0, 0), Vector3(0, 3.0, 0))
			carried_crate = null
	else:
		ammo = 0
		is_tank = false
	_update_visual_state()

func _update_visual_state() -> void:
	if _select_ring != null:
		_select_ring.visible = is_player_controlled
		var rscale := 1.45 if is_tank else 1.0
		_select_ring.scale = Vector3(rscale, 1.0, rscale)
	if _tank_group != null:
		_tank_group.visible = is_tank
	if _soldier_group != null:
		_soldier_group.position.y = 0.65 if is_tank else 0.0
		_soldier_group.scale = Vector3(0.72, 0.72, 0.72) if is_tank else Vector3.ONE
	if _weapon_mesh != null:
		_weapon_mesh.visible = (not is_tank and weapon != "none" and carried_crate == null)
		var mat := _weapon_mesh.material_override as StandardMaterial3D
		if mat != null:
			if weapon == "pistol":
				mat.albedo_color = Color(0.85, 0.85, 0.9)
				_weapon_mesh.scale = Vector3(0.7, 0.7, 0.65)
			elif weapon == "bazooka":
				mat.albedo_color = Color(0.95, 0.2, 0.15)
				_weapon_mesh.scale = Vector3(1.15, 1.15, 1.25)
			elif weapon == "heavy":
				mat.albedo_color = Color(1.0, 0.78, 0.1)
				_weapon_mesh.scale = Vector3(1.3, 1.3, 1.35)
	if _hp_bar_fill != null:
		var ratio := clampf(hp / max_hp, 0.01, 1.0)
		_hp_bar_fill.scale.x = ratio

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("is_match_active") and not main_node.is_match_active():
		return

	if fire_cooldown > 0.0:
		fire_cooldown -= delta

	if _knockback.length_squared() > 0.05:
		_knockback = _knockback.lerp(Vector3.ZERO, 8.0 * delta)
	else:
		_knockback = Vector3.ZERO

	var move_dir := Vector3.ZERO
	if is_player_controlled:
		move_dir = _get_player_input()
	else:
		move_dir = _run_ai(delta)

	var spd := move_speed
	if is_tank:
		spd = move_speed * 0.88
	elif carried_crate != null:
		spd = move_speed * 0.82

	if not is_player_controlled and team == 1 and main_node != null and main_node.has_method("get_ai_speed_mult"):
		spd *= main_node.get_ai_speed_mult()

	velocity.x = move_dir.x * spd + _knockback.x
	velocity.z = move_dir.z * spd + _knockback.z
	velocity.y = 0.0

	move_and_slide()
	global_position.y = 0.0
	global_position.x = clampf(global_position.x, -21.0, 21.0)
	global_position.z = clampf(global_position.z, -14.0, 14.0)

	if move_dir.length_squared() > 0.04:
		_facing = move_dir.normalized()
		var target_yaw := atan2(-_facing.x, -_facing.z)
		var turn_spd := 7.0 if is_tank else 12.0
		_body_root.rotation.y = lerp_angle(_body_root.rotation.y, target_yaw, turn_spd * delta)
		if not is_tank:
			_bob_phase += delta * 14.0
			_body_root.position.y = absf(sin(_bob_phase)) * 0.16
		else:
			_body_root.position.y = 0.0
	else:
		_body_root.position.y = lerpf(_body_root.position.y, 0.0, 10.0 * delta)

	if carried_crate != null:
		if is_instance_valid(carried_crate):
			carried_crate.global_position = global_position + Vector3(0, 1.95, 0)
			carried_crate.rotation.y = _body_root.rotation.y
		else:
			carried_crate = null
			_update_visual_state()

	_update_visual_state()

func _get_player_input() -> Vector3:
	var main_node := get_tree().current_scene
	var joy := Vector2.ZERO
	if main_node != null and main_node.has_method("get_joystick_vector"):
		joy = main_node.get_joystick_vector()

	var kx := Input.get_axis("ui_left", "ui_right")
	var kz := Input.get_axis("ui_up", "ui_down")
	var vec := Vector2(joy.x + kx, joy.y + kz)
	if vec.length() > 1.0:
		vec = vec.normalized()
	return Vector3(vec.x, 0.0, vec.y)

func _run_ai(delta: float) -> Vector3:
	_ai_timer -= delta
	var main_node := get_tree().current_scene
	var pad: Node3D = null
	if main_node != null and main_node.has_method("get_team_pad"):
		pad = main_node.get_team_pad(team)

	var order_attack := false
	if team == 0 and main_node != null and main_node.has_method("is_blue_order_attack"):
		order_attack = main_node.is_blue_order_attack()

	# 1. If carrying a crate -> bring to team Stacking Pad
	if carried_crate != null and is_instance_valid(carried_crate) and pad != null:
		var to_pad := pad.global_position - global_position
		to_pad.y = 0.0
		if to_pad.length() < 2.2:
			action_crate()
			var pwr: int = pad.get_effective_power()
			if pwr >= 4 or (pwr >= 2 and randf() < 0.65) or (weapon == "none" and pwr >= 1 and randf() < 0.45):
				action_build()
			return Vector3.ZERO
		return to_pad.normalized()

	# 2. If pad has crates ready and unit is unarmed -> trigger build
	if pad != null and weapon == "none" and pad.get_effective_power() >= 2:
		var to_pad2 := pad.global_position - global_position
		to_pad2.y = 0.0
		if to_pad2.length() < 2.5:
			action_build()
			return Vector3.ZERO
		return to_pad2.normalized()

	# 3. Decide between ATTACK vs COLLECT_CRATE
	var enemy_unit := _find_nearest_enemy_unit()
	var should_fight := (weapon != "none" and ammo > 0) or order_attack
	if team == 1 and weapon == "none" and enemy_unit != null and global_position.distance_to(enemy_unit.global_position) < 6.5:
		should_fight = true

	if should_fight:
		var target_pos := Vector3.ZERO
		var has_target := false
		if enemy_unit != null:
			target_pos = enemy_unit.global_position
			has_target = true
		else:
			var enemy_base := _find_enemy_base()
			if enemy_base != null:
				target_pos = enemy_base.global_position
				has_target = true

		if has_target:
			var to_enemy := target_pos - global_position
			to_enemy.y = 0.0
			var dist := to_enemy.length()
			if dist > 0.05:
				_facing = to_enemy.normalized()
				_body_root.rotation.y = atan2(-_facing.x, -_facing.z)

			var attack_range := 11.5 if is_tank else (9.5 if weapon != "none" else 2.2)
			if dist <= attack_range:
				action_fire()
				if dist < attack_range * 0.55:
					return -to_enemy.normalized() * 0.35
				return Vector3.ZERO
			return to_enemy.normalized()

	# 4. Collect nearest free crate (prioritize Golden Crate if nearby)
	if not is_tank and pad != null and pad.has_space():
		var crate := _find_nearest_free_crate()
		if crate != null:
			var to_crate := crate.global_position - global_position
			to_crate.y = 0.0
			if to_crate.length() < 1.7:
				action_crate()
				return Vector3.ZERO
			return to_crate.normalized()

	# 5. Patrol center
	if _ai_timer <= 0.0:
		_ai_timer = 1.6
		var ang := randf() * TAU
		_ai_wander_dir = Vector3(cos(ang), 0.0, sin(ang))
	return _ai_wander_dir * 0.6

func _find_nearest_free_crate() -> Node3D:
	var best: Node3D = null
	var best_score := 999.0
	for c in get_tree().get_nodes_in_group("crates"):
		if not is_instance_valid(c) or c.is_carried or c.is_on_pad or c.is_falling:
			continue
		var d := global_position.distance_to(c.global_position)
		var score := d - (4.0 if c.is_golden else 0.0)
		if score < best_score:
			best_score = score
			best = c
	return best

func _find_nearest_enemy_unit() -> Node3D:
	var best: Node3D = null
	var best_d := 999.0
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead or u.team == team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			best = u
	return best

func _find_enemy_base() -> Node3D:
	for b in get_tree().get_nodes_in_group("bases"):
		if is_instance_valid(b) and b.get_meta("team", -1) != team:
			return b
	return null

func _auto_aim_for_player() -> void:
	var max_range := 14.5 if is_tank else 12.5
	var best_pos := Vector3.ZERO
	var best_dist := max_range
	var found := false

	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead or u.team == team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d < best_dist:
			best_dist = d
			best_pos = u.global_position
			found = true

	if not found:
		var ebase := _find_enemy_base()
		if ebase != null:
			var bd := global_position.distance_to(ebase.global_position)
			if bd < max_range + 1.5:
				best_pos = ebase.global_position
				found = true

	if found:
		var dir := best_pos - global_position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			_facing = dir.normalized()
			_body_root.rotation.y = atan2(-_facing.x, -_facing.z)

func action_crate() -> void:
	if is_dead or is_tank:
		return
	var main_node := get_tree().current_scene
	var pad: Node3D = null
	if main_node != null and main_node.has_method("get_team_pad"):
		pad = main_node.get_team_pad(team)

	if carried_crate != null and is_instance_valid(carried_crate):
		if pad != null and global_position.distance_to(pad.global_position) < 3.4 and pad.has_space():
			pad.add_crate(carried_crate)
			carried_crate = null
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("drop")
			_update_visual_state()
			return
		var toss_pos := global_position + _facing * 1.1 + Vector3(0, 1.2, 0)
		carried_crate.drop_or_throw(toss_pos, _facing * 6.5 + Vector3(0, 4.5, 0))
		carried_crate = null
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("drop")
		_update_visual_state()
		return

	var nearest: Node3D = null
	var best_d := 2.4
	for c in get_tree().get_nodes_in_group("crates"):
		if not is_instance_valid(c) or c.is_carried or c.is_falling:
			continue
		var d := global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			nearest = c

	if nearest != null:
		nearest.pick_up(self)
		carried_crate = nearest
		if nearest.is_golden:
			hp = minf(max_hp, hp + 30.0)
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				main_node.show_banner("GOLDEN CRATE! (+30 HP & 2x POWER DI PAD)")
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("pickup", 1.5 if nearest.is_golden else 0.0)
		_update_visual_state()

func action_build() -> void:
	if is_dead:
		return
	var main_node := get_tree().current_scene
	if main_node == null or not main_node.has_method("get_team_pad"):
		return
	var pad: Node3D = main_node.get_team_pad(team)
	if pad != null and global_position.distance_to(pad.global_position) < 4.6:
		var msg: String = pad.try_build(self)
		if msg != "" and team == 0 and main_node.has_method("show_banner"):
			main_node.show_banner(msg)

func action_fire() -> void:
	if is_dead or fire_cooldown > 0.0:
		return

	var main_node := get_tree().current_scene

	if carried_crate != null:
		action_crate()
		return

	if is_player_controlled:
		_auto_aim_for_player()

	var cd_mult := 1.0
	if not is_player_controlled and team == 1 and main_node != null and main_node.has_method("get_ai_fire_mult"):
		cd_mult = main_node.get_ai_fire_mult()

	if weapon == "none" or ammo <= 0:
		fire_cooldown = 0.55 * cd_mult
		var enemy := _find_nearest_enemy_unit()
		if enemy != null and global_position.distance_to(enemy.global_position) < 2.6:
			enemy.take_damage(16.0, _facing * 5.0)
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("hit")
			return
		var ebase := _find_enemy_base()
		if ebase != null and global_position.distance_to(ebase.global_position) < 3.4:
			if main_node != null and main_node.has_method("damage_base"):
				main_node.damage_base(ebase.get_meta("team", 1), 15.0)
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("hit")
		return

	var proj := Node3D.new()
	proj.set_script(ProjectileScript)
	proj.team = team
	proj.direction = _facing.normalized()

	if weapon == "pistol":
		fire_cooldown = 0.35 * cd_mult
		proj.speed = 26.0
		proj.damage = 22.0
		proj.splash_radius = 0.0
		proj.color = Color(0.2, 0.95, 1.0) if team == 0 else Color(1.0, 0.55, 0.2)
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("pistol", -2.0)
	elif weapon == "bazooka":
		fire_cooldown = 0.85 * cd_mult
		proj.speed = 18.0
		proj.damage = 55.0
		proj.splash_radius = 3.5
		proj.color = Color(1.0, 0.35, 0.1)
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("bazooka")
	elif weapon == "tank":
		fire_cooldown = 0.72 * cd_mult
		proj.speed = 23.0
		proj.damage = 78.0
		proj.splash_radius = 4.6
		proj.is_tank_shell = true
		proj.color = Color(1.0, 0.9, 0.2)
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("tank", 1.0)
		if main_node != null and main_node.has_method("add_camera_shake"):
			main_node.add_camera_shake(0.25)
	else:
		fire_cooldown = 0.48 * cd_mult
		proj.speed = 22.0
		proj.damage = 42.0
		proj.splash_radius = 2.6
		proj.color = Color(1.0, 0.85, 0.15)
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("bazooka", -1.5)

	ammo -= 1
	if ammo <= 0:
		weapon = "none"
		if is_tank:
			is_tank = false
			max_hp = 100.0
			hp = minf(hp, 100.0)

	get_tree().current_scene.add_child(proj)
	var muzzle_dist := 1.85 if is_tank else 0.95
	var muzzle_y := 1.2 if is_tank else 1.05
	proj.global_position = global_position + Vector3(0, muzzle_y, 0) + _facing.normalized() * muzzle_dist
	_update_visual_state()

func take_damage(amount: float, impulse: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	var main_node := get_tree().current_scene
	hp -= amount
	_knockback += impulse * (0.25 if is_tank else 1.0)

	if main_node != null and main_node.has_method("spawn_damage_popup"):
		main_node.spawn_damage_popup(
			global_position + Vector3(0, 2.4, 0),
			int(roundf(amount)),
			Color(1.0, 0.92, 0.2) if amount >= 50.0 else Color(1.0, 0.4, 0.35)
		)

	if hp <= 0.0:
		if is_tank:
			is_tank = false
			weapon = "none"
			ammo = 0
			max_hp = 100.0
			hp = 45.0
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("explosion", 2.0)
			if main_node != null and main_node.has_method("add_camera_shake"):
				main_node.add_camera_shake(0.55)
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				main_node.show_banner("TANK HANCUR! BUDDY SELAMAT!")
			_update_visual_state()
			return

		hp = 0.0
		is_dead = true
		if carried_crate != null and is_instance_valid(carried_crate):
			carried_crate.drop_or_throw(global_position + Vector3(0, 1.0, 0), Vector3(0, 3.0, 0))
			carried_crate = null
		if main_node != null and main_node.has_method("on_unit_died"):
			main_node.on_unit_died(self)
		queue_free()
	else:
		_update_visual_state()
