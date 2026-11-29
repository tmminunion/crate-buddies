extends Node3D

const ProjectileScript = preload("res://scripts/Projectile.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")

var team: int = 0
var team_color: Color = Color(0.09, 0.20, 0.50)
var glow_color: Color = Color(0.24, 0.65, 1.0)
var max_hp: float = 220.0
var hp: float = 220.0
var is_dead: bool = false

var _head: Node3D
var _hp_bar_fill: MeshInstance3D
var _fire_cd: float = 0.0

func _ready() -> void:
	add_to_group("turrets")
	_build_visual()

func _build_visual() -> void:
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.18, 0.20, 0.26)
	base_mat.metallic = 0.55
	base_mat.roughness = 0.40

	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = team_color
	tmat.roughness = 0.42

	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = glow_color
	gmat.emission_enabled = true
	gmat.emission = glow_color
	gmat.emission_energy_multiplier = 1.5

	# Tripod pedestal
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.55
	pm.bottom_radius = 0.82
	pm.height = 0.95
	ped.mesh = pm
	ped.position = Vector3(0, 0.48, 0)
	ped.material_override = base_mat
	add_child(ped)

	# Rotating gun head
	_head = Node3D.new()
	_head.position = Vector3(0, 1.18, 0)
	add_child(_head)

	var housing := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.88, 0.64, 1.05)
	housing.mesh = hm
	housing.material_override = tmat
	_head.add_child(housing)

	for sx in [-0.22, 0.22]:
		var barrel := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.09
		bm.bottom_radius = 0.10
		bm.height = 1.15
		barrel.mesh = bm
		barrel.rotation.x = PI * 0.5
		barrel.position = Vector3(sx, 0.04, -0.78)
		barrel.material_override = base_mat
		_head.add_child(barrel)

		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.12
		tm.bottom_radius = 0.12
		tm.height = 0.15
		tip.mesh = tm
		tip.rotation.x = PI * 0.5
		tip.position = Vector3(sx, 0.04, -1.35)
		tip.material_override = gmat
		_head.add_child(tip)

	# Overhead HP bar
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.08, 0.10, 0.14)
	var hp_bg := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(1.30, 0.14, 0.08)
	hp_bg.mesh = bgm
	hp_bg.position = Vector3(0, 2.25, 0)
	hp_bg.material_override = dark_mat
	add_child(hp_bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.22, 0.16, 0.10)
	_hp_bar_fill.mesh = fbm
	_hp_bar_fill.position = Vector3(0, 2.25, 0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = glow_color
	hmat.emission_enabled = true
	hmat.emission = glow_color
	hmat.emission_energy_multiplier = 0.85
	_hp_bar_fill.material_override = hmat
	add_child(_hp_bar_fill)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("is_match_active") and not main_node.is_match_active():
		return

	if _fire_cd > 0.0:
		_fire_cd -= delta

	# Acquire nearest enemy unit within 16.5m with clear line of sight
	var target: Node3D = null
	var best_d: float = 16.5
	var muzzle_origin := global_position + Vector3(0, 1.25, 0)
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead or u.team == team:
			continue
		var d: float = global_position.distance_to(u.global_position)
		if d < best_d:
			if main_node != null and main_node.has_method("has_line_of_sight"):
				if not main_node.has_line_of_sight(muzzle_origin, u.global_position + Vector3(0, 1.1, 0)):
					continue
			best_d = d
			target = u

	if target != null:
		var to_t: Vector3 = target.global_position - global_position
		to_t.y = 0.0
		if to_t.length_squared() > 0.01:
			var aim := to_t.normalized()
			var yaw := atan2(-aim.x, -aim.z)
			_head.rotation.y = lerp_angle(_head.rotation.y, yaw, 10.0 * delta)
			if _fire_cd <= 0.0:
				_fire_cd = 0.85
				var proj := Node3D.new()
				proj.set_script(ProjectileScript)
				proj.team = team
				proj.direction = aim
				proj.speed = 25.0
				proj.damage = 16.0
				proj.splash_radius = 0.0
				proj.color = glow_color
				get_tree().current_scene.add_child(proj)
				proj.global_position = muzzle_origin + aim * 1.45
				if main_node != null and main_node.has_method("play_sfx") and team == 0:
					main_node.play_sfx("pistol", -5.0)
	else:
		_head.rotation.y += delta * 0.45

func take_damage(amount: float, _impulse: Vector3 = Vector3.ZERO, attacker_team: int = -1) -> void:
	if is_dead:
		return
	hp -= amount
	var main_node := get_tree().current_scene
	if main_node != null:
		if attacker_team >= 0 and attacker_team != team and main_node.has_method("record_aggro"):
			main_node.record_aggro(team, attacker_team, amount * 0.6)
		if main_node.has_method("spawn_damage_popup"):
			main_node.spawn_damage_popup(global_position + Vector3(0, 2.35, 0), int(roundf(amount)), Color(1.0, 0.55, 0.2))
	if _hp_bar_fill != null:
		_hp_bar_fill.scale.x = clampf(hp / maxf(max_hp, 1.0), 0.01, 1.0)
	if hp <= 0.0:
		is_dead = true
		if main_node != null:
			if main_node.has_method("spawn_explosion_fx"):
				main_node.spawn_explosion_fx(global_position + Vector3(0, 1.0, 0), 1.8, Color(1.0, 0.55, 0.12))
			if main_node.has_method("play_sfx"):
				main_node.play_sfx("explosion", -1.0)
		queue_free()
