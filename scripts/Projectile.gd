extends Node3D

var team: int = 0
var direction: Vector3 = Vector3.FORWARD
var speed: float = 24.0
var damage: float = 18.0
var splash_radius: float = 0.0
var lifetime: float = 2.2
var color: Color = Color(1.0, 0.9, 0.2)

var _age: float = 0.0

func _ready() -> void:
	_build_visual()

func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6

	if splash_radius > 0.1:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.22
		cyl.height = 0.85
		mesh.mesh = cyl
		mesh.rotation.x = PI * 0.5
	else:
		var sph := SphereMesh.new()
		sph.radius = 0.22
		sph.height = 0.44
		mesh.mesh = sph

	mesh.material_override = mat
	add_child(mesh)
	if direction.length_squared() > 0.001:
		look_at(global_position + direction, Vector3.UP)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return

	global_position += direction * speed * delta

	# Check hit on enemy units
	for unit in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(unit) or unit.is_dead:
			continue
		if unit.team == team:
			continue
		var dist := Vector2(global_position.x - unit.global_position.x, global_position.z - unit.global_position.z).length()
		if dist < 1.15:
			_explode_and_damage(unit)
			return

	# Check hit on enemy base
	for base_node in get_tree().get_nodes_in_group("bases"):
		if not is_instance_valid(base_node):
			continue
		if base_node.get_meta("team", -1) == team:
			continue
		var bdist := Vector2(global_position.x - base_node.global_position.x, global_position.z - base_node.global_position.z).length()
		if bdist < 2.2:
			var main_node := get_tree().current_scene
			if main_node != null and main_node.has_method("damage_base"):
				main_node.damage_base(base_node.get_meta("team", 1), damage)
			_spawn_hit_fx()
			queue_free()
			return

	# Out of bounds
	if absf(global_position.x) > 24.0 or absf(global_position.z) > 17.0:
		queue_free()

func _explode_and_damage(direct_target: Node3D) -> void:
	if splash_radius > 0.1:
		for unit in get_tree().get_nodes_in_group("units"):
			if not is_instance_valid(unit) or unit.is_dead:
				continue
			if unit.team == team:
				continue
			var d := global_position.distance_to(unit.global_position)
			if d <= splash_radius:
				var falloff := 1.0 - clampf(d / (splash_radius + 0.5), 0.0, 0.55)
				unit.take_damage(damage * falloff, direction * 8.0)
	else:
		direct_target.take_damage(damage, direction * 3.5)

	_spawn_hit_fx()
	queue_free()

func _spawn_hit_fx() -> void:
	var fx := MeshInstance3D.new()
	var sph := SphereMesh.new()
	var rad := 1.6 if splash_radius > 0.1 else 0.55
	sph.radius = rad
	sph.height = rad * 2.0
	fx.mesh = sph

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.1, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.05)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx.material_override = mat

	get_tree().current_scene.add_child(fx)
	fx.global_position = global_position

	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector3(1.5, 1.5, 1.5), 0.18)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.tween_callback(fx.queue_free)
