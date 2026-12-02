extends CharacterBody3D

const ProjectileScript = preload("res://scripts/Projectile.gd")

# npc_type: "cargo" (Kurir Peti), "boss" (Mega Welder Bukit Tengah), "thief" (Pencuri Peti)
var npc_type: String = "cargo"
var is_dead: bool = false
var max_hp: float = 160.0
var hp: float = 160.0
var move_speed: float = 5.0

var _body_root: Node3D
var _hp_bar_fill: MeshInstance3D
var _spin_node: Node3D
var _goal: Vector3 = Vector3.ZERO
var _goal_timer: float = 0.0
var _fire_cd: float = 0.0
var _stolen_crate: Node3D = null
var _anim_t: float = 0.0
var _last_attacker_team: int = -1

func _ready() -> void:
	add_to_group("neutral_npcs")
	if npc_type == "boss":
		max_hp = 420.0
		move_speed = 3.3
	elif npc_type == "thief":
		max_hp = 115.0
		move_speed = 6.7
	else:
		max_hp = 170.0
		move_speed = 4.8
	hp = max_hp
	_build_visual()
	_pick_new_goal()

func _build_visual() -> void:
	var col_shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.15 if npc_type == "boss" else 0.65
	cap.height = 2.6 if npc_type == "boss" else 1.5
	col_shape.shape = cap
	col_shape.position = Vector3(0, cap.height * 0.5, 0)
	add_child(col_shape)

	_body_root = Node3D.new()
	add_child(_body_root)

	if npc_type == "boss":
		_build_boss_mesh()
	elif npc_type == "thief":
		_build_thief_mesh()
	else:
		_build_cargo_mesh()

	# Overhead HP bar
	var bar_y: float = 3.85 if npc_type == "boss" else 2.55
	var bar_w: float = 2.1 if npc_type == "boss" else 1.25
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.08, 0.10, 0.14)

	var hp_bg := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(bar_w + 0.08, 0.16, 0.08)
	hp_bg.mesh = bgm
	hp_bg.position = Vector3(0, bar_y, 0)
	hp_bg.material_override = dark_mat
	add_child(hp_bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(bar_w, 0.18, 0.10)
	_hp_bar_fill.mesh = fbm
	_hp_bar_fill.position = Vector3(0, bar_y, 0)
	var hp_mat := StandardMaterial3D.new()
	hp_mat.albedo_color = Color(1.0, 0.45, 0.10) if npc_type == "boss" else (Color(0.95, 0.25, 0.95) if npc_type == "thief" else Color(0.15, 0.90, 1.0))
	hp_mat.emission_enabled = true
	hp_mat.emission = hp_mat.albedo_color
	hp_mat.emission_energy_multiplier = 0.9
	_hp_bar_fill.material_override = hp_mat
	add_child(_hp_bar_fill)

	var lbl := Label3D.new()
	lbl.text = "BOSS MEGA WELDER" if npc_type == "boss" else ("SCRAP THIEF" if npc_type == "thief" else "CARGO BOT")
	lbl.position = Vector3(0, bar_y + 0.42, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 38 if npc_type == "boss" else 30
	lbl.outline_size = 8
	lbl.modulate = hp_mat.albedo_color
	add_child(lbl)

func _build_boss_mesh() -> void:
	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = Color(0.18, 0.20, 0.26)
	armor_mat.metallic = 0.65
	armor_mat.roughness = 0.35

	var copper_mat := StandardMaterial3D.new()
	copper_mat.albedo_color = Color(0.84, 0.44, 0.16)
	copper_mat.metallic = 0.55
	copper_mat.roughness = 0.32

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.48, 0.08)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.40, 0.05)
	glow_mat.emission_energy_multiplier = 1.8

	# Heavy armored torso
	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.95
	bm.bottom_radius = 1.10
	bm.height = 1.9
	body.mesh = bm
	body.position = Vector3(0, 1.45, 0)
	body.material_override = armor_mat
	_body_root.add_child(body)

	# Domed copper welder head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.92
	hm.height = 1.5
	head.mesh = hm
	head.position = Vector3(0, 2.55, 0)
	head.material_override = copper_mat
	_body_root.add_child(head)

	# Glowing welding visor
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(1.15, 0.34, 0.35)
	visor.mesh = vm
	visor.position = Vector3(0, 2.52, -0.78)
	visor.material_override = glow_mat
	_body_root.add_child(visor)

	# Dual plasma cannons on shoulders
	for sx in [-1.25, 1.25]:
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.55, 0.65, 1.45)
		arm.mesh = am
		arm.position = Vector3(sx, 1.85, -0.35)
		arm.material_override = armor_mat
		_body_root.add_child(arm)

		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.18
		tm.bottom_radius = 0.18
		tm.height = 0.25
		tip.mesh = tm
		tip.rotation.x = PI * 0.5
		tip.position = Vector3(sx, 1.85, -1.12)
		tip.material_override = glow_mat
		_body_root.add_child(tip)

	# Rotating energy halo
	_spin_node = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.35
	tor.outer_radius = 1.52
	_spin_node.mesh = tor
	_spin_node.position = Vector3(0, 0.28, 0)
	_spin_node.material_override = glow_mat
	_body_root.add_child(_spin_node)

func _build_cargo_mesh() -> void:
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.16, 0.24, 0.34)
	hull_mat.metallic = 0.55
	hull_mat.roughness = 0.32

	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.albedo_color = Color(0.14, 0.90, 1.0)
	cyan_mat.emission_enabled = true
	cyan_mat.emission = Color(0.12, 0.86, 1.0)
	cyan_mat.emission_energy_multiplier = 1.6

	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.18, 0.92, 0.45)
	crate_mat.emission_enabled = true
	crate_mat.emission = Color(0.14, 0.85, 0.38)
	crate_mat.emission_energy_multiplier = 0.55

	# Hover chassis
	var hull := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.5, 0.55, 2.1)
	hull.mesh = hm
	hull.position = Vector3(0, 0.95, 0)
	hull.material_override = hull_mat
	_body_root.add_child(hull)

	# Glowing hover thruster ring
	_spin_node = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.85
	tor.outer_radius = 1.05
	_spin_node.mesh = tor
	_spin_node.position = Vector3(0, 0.45, 0)
	_spin_node.material_override = cyan_mat
	_body_root.add_child(_spin_node)

	# 2 glowing loot crates stacked on deck
	for cz in [-0.42, 0.42]:
		var c := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.75, 0.65, 0.72)
		c.mesh = cb
		c.position = Vector3(0, 1.55, cz)
		c.material_override = crate_mat if cz < 0.0 else cyan_mat
		_body_root.add_child(c)

func _build_thief_mesh() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.32, 0.14, 0.46)
	body_mat.roughness = 0.40

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(1.0, 0.80, 0.12)
	accent_mat.emission_enabled = true
	accent_mat.emission = Color(1.0, 0.68, 0.10)
	accent_mat.emission_energy_multiplier = 1.4

	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.58
	sm.height = 1.05
	body.mesh = sm
	body.position = Vector3(0, 0.85, 0)
	body.material_override = body_mat
	_body_root.add_child(body)

	var eye := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.72, 0.22, 0.25)
	eye.mesh = em
	eye.position = Vector3(0, 0.95, -0.48)
	eye.material_override = accent_mat
	_body_root.add_child(eye)

	_spin_node = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.56
	tor.outer_radius = 0.68
	_spin_node.mesh = tor
	_spin_node.position = Vector3(0, 0.18, 0)
	_spin_node.material_override = accent_mat
	_body_root.add_child(_spin_node)

func _pick_new_goal() -> void:
	var main_node := get_tree().current_scene
	if npc_type == "boss":
		var ang: float = randf() * TAU
		var rad: float = randf_range(1.5, 5.5)
		_goal = Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		_goal_timer = randf_range(3.5, 6.0)
		return
	var half_v := Vector2(46.0, 30.0)
	if main_node != null and main_node.has_method("get_arena_half"):
		var hv: Vector2 = main_node.get_arena_half()
		half_v = hv - Vector2(14.0, 14.0)
	for i in range(12):
		var gx: float = randf_range(-half_v.x, half_v.x)
		var gz: float = randf_range(-half_v.y, half_v.y)
		if main_node == null or not main_node.has_method("is_water_at") or not main_node.is_water_at(gx, gz):
			_goal = Vector3(gx, 0.0, gz)
			break
	_goal_timer = randf_range(6.0, 10.0)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("is_match_active") and not main_node.is_match_active():
		return

	_anim_t += delta
	_goal_timer -= delta
	if _fire_cd > 0.0:
		_fire_cd -= delta
	if _spin_node != null:
		_spin_node.rotation.y += delta * 2.5

	var move_dir := Vector3.ZERO
	if npc_type == "boss":
		move_dir = _ai_boss(delta)
	elif npc_type == "thief":
		move_dir = _ai_thief(delta)
	else:
		move_dir = _ai_cargo(delta)

	velocity.x = move_dir.x * move_speed
	velocity.z = move_dir.z * move_speed
	velocity.y = 0.0
	move_and_slide()

	var nx: float = global_position.x
	var nz: float = global_position.z
	if main_node != null and main_node.has_method("get_arena_half"):
		var hv: Vector2 = main_node.get_arena_half() - Vector2(6.0, 6.0)
		nx = clampf(nx, -hv.x, hv.x)
		nz = clampf(nz, -hv.y, hv.y)
	var gy: float = 0.0
	if main_node != null and main_node.has_method("get_surface_height"):
		gy = main_node.get_surface_height(nx, nz)
	global_position = Vector3(nx, gy, nz)

	if move_dir.length_squared() > 0.04:
		var yaw := atan2(-move_dir.x, -move_dir.z)
		_body_root.rotation.y = lerp_angle(_body_root.rotation.y, yaw, 7.0 * delta)

	if npc_type == "cargo":
		_body_root.position.y = sin(_anim_t * 3.2) * 0.18
	elif npc_type == "thief" and _stolen_crate != null:
		if is_instance_valid(_stolen_crate):
			_stolen_crate.global_position = global_position + Vector3(0, 1.9, 0)
		else:
			_stolen_crate = null

func _ai_cargo(_delta: float) -> Vector3:
	var to_g := _goal - global_position
	to_g.y = 0.0
	if to_g.length() < 3.0 or _goal_timer <= 0.0:
		_pick_new_goal()
		to_g = _goal - global_position
		to_g.y = 0.0
	return to_g.normalized() if to_g.length_squared() > 0.04 else Vector3.ZERO

func _ai_boss(_delta: float) -> Vector3:
	# Find nearest player/AI unit within 15m to guard center plateau
	var target_u: Node3D = null
	var best_d: float = 15.0
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		var d: float = global_position.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			target_u = u

	if target_u != null:
		var to_u: Vector3 = target_u.global_position - global_position
		to_u.y = 0.0
		if to_u.length_squared() > 0.01:
			var aim_dir: Vector3 = to_u.normalized()
			_body_root.rotation.y = atan2(-aim_dir.x, -aim_dir.z)
			if _fire_cd <= 0.0:
				_fire_cd = 1.35
				var proj := Node3D.new()
				proj.set_script(ProjectileScript)
				proj.team = -1  # Neutral boss hits any team
				proj.direction = aim_dir
				proj.speed = 19.0
				proj.damage = 28.0
				proj.splash_radius = 2.6
				proj.color = Color(1.0, 0.45, 0.08)
				get_tree().current_scene.add_child(proj)
				proj.global_position = global_position + Vector3(0, 1.85, 0) + aim_dir * 1.4
				var main_node := get_tree().current_scene
				if main_node != null and main_node.has_method("play_sfx"):
					main_node.play_sfx("bazooka", -3.0)
		return Vector3.ZERO

	# Patrol center plateau
	var to_g := _goal - global_position
	to_g.y = 0.0
	if to_g.length() < 1.5 or _goal_timer <= 0.0:
		_pick_new_goal()
		to_g = _goal - global_position
		to_g.y = 0.0
	return to_g.normalized() if to_g.length_squared() > 0.04 else Vector3.ZERO

func _ai_thief(_delta: float) -> Vector3:
	if _stolen_crate != null and is_instance_valid(_stolen_crate):
		# Run away with stolen crate!
		var to_g := _goal - global_position
		to_g.y = 0.0
		if to_g.length() < 3.5 or _goal_timer <= 0.0:
			_pick_new_goal()
			to_g = _goal - global_position
			to_g.y = 0.0
		return to_g.normalized() if to_g.length_squared() > 0.04 else Vector3.ZERO

	# Look for nearest normal/golden crate to steal
	var best_c: Node3D = null
	var best_d: float = 42.0
	for c in get_tree().get_nodes_in_group("crates"):
		if not is_instance_valid(c) or c.is_carried or c.is_falling:
			continue
		if c.crate_type == "bomb":
			continue
		if c.is_on_pad and c.pad_owner != null and c.pad_owner.has_method("is_busy") and c.pad_owner.is_busy():
			continue
		var d: float = global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best_c = c

	if best_c != null:
		var to_c: Vector3 = best_c.global_position - global_position
		to_c.y = 0.0
		if to_c.length() < 1.8:
			best_c.pick_up(self)
			_stolen_crate = best_c
			_pick_new_goal()
			return Vector3.ZERO
		return to_c.normalized()

	return _ai_cargo(_delta)

func take_damage(amount: float, _impulse: Vector3 = Vector3.ZERO, attacker_team: int = -1) -> void:
	if is_dead:
		return
	if attacker_team >= 0:
		_last_attacker_team = attacker_team
	hp -= amount
	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("spawn_damage_popup"):
		main_node.spawn_damage_popup(global_position + Vector3(0, 3.2 if npc_type == "boss" else 2.4, 0), int(roundf(amount)), Color(1.0, 0.85, 0.2))
	if _hp_bar_fill != null:
		_hp_bar_fill.scale.x = clampf(hp / maxf(max_hp, 1.0), 0.01, 1.0)
	if hp <= 0.0:
		_die()

func _die() -> void:
	is_dead = true
	var main_node := get_tree().current_scene
	if _stolen_crate != null and is_instance_valid(_stolen_crate):
		_stolen_crate.drop_or_throw(global_position + Vector3(0, 1.2, 0), Vector3(0, 4.0, 0))
		_stolen_crate = null
	if main_node != null and main_node.has_method("on_neutral_npc_died"):
		main_node.on_neutral_npc_died(npc_type, global_position, _last_attacker_team)
	queue_free()
