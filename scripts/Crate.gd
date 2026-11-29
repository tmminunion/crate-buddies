extends Node3D

const CrateModel: PackedScene = preload("res://assets/models/crate.glb")
const CrateGoldModel: PackedScene = preload("res://assets/models/crate_gold.glb")

var is_carried: bool = false
var is_on_pad: bool = false
var is_golden: bool = false
var carrier: Node3D = null
var pad_owner: Node3D = null
var velocity: Vector3 = Vector3.ZERO
var is_falling: bool = true

var _visual_root: Node3D
var _aura_ring: MeshInstance3D
var _spin_phase: float = 0.0

func _ready() -> void:
	add_to_group("crates")
	_build_visual()

func _build_visual() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	var scene: PackedScene = CrateGoldModel if is_golden else CrateModel
	if scene != null:
		var inst := scene.instantiate()
		_visual_root.add_child(inst)
		if is_golden:
			_apply_gold_glow(inst)
	else:
		# Fallback procedural crate
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.1, 1.1, 1.1)
		mesh.mesh = box
		mesh.position = Vector3(0, 0.55, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.86, 0.15) if is_golden else Color(0.92, 0.68, 0.22)
		mesh.material_override = mat
		_visual_root.add_child(mesh)

	if is_golden:
		_aura_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.72
		torus.outer_radius = 0.88
		_aura_ring.mesh = torus
		_aura_ring.position = Vector3(0, 0.08, 0)
		var amat := StandardMaterial3D.new()
		amat.albedo_color = Color(1.0, 0.85, 0.15, 0.85)
		amat.emission_enabled = true
		amat.emission = Color(1.0, 0.78, 0.1)
		amat.emission_energy_multiplier = 1.8
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_aura_ring.material_override = amat
		add_child(_aura_ring)

func _apply_gold_glow(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src_mat := mi.mesh.surface_get_material(s)
				if src_mat is StandardMaterial3D and src_mat.resource_name.contains("CrateWood"):
					var dup := src_mat.duplicate() as StandardMaterial3D
					dup.emission_enabled = true
					dup.emission = Color(1.0, 0.75, 0.12)
					dup.emission_energy_multiplier = 0.65
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_apply_gold_glow(child)

func _physics_process(delta: float) -> void:
	if is_golden:
		_spin_phase += delta * 2.4
		if not is_carried and not is_on_pad:
			_visual_root.rotation.y = _spin_phase
			_visual_root.position.y = absf(sin(_spin_phase * 1.5)) * 0.16
		else:
			_visual_root.position.y = 0.0
		if _aura_ring != null:
			_aura_ring.visible = (not is_carried and not is_falling)
			var pulse := 1.0 + sin(_spin_phase * 3.0) * 0.12
			_aura_ring.scale = Vector3(pulse, 1.0, pulse)

	if is_carried:
		return

	var main_node := get_tree().current_scene
	var has_terrain: bool = main_node != null and main_node.has_method("get_ground_height")

	if is_falling or velocity.length_squared() > 0.01:
		velocity.y -= 26.0 * delta
		global_position += velocity * delta
		# batas arena mengikuti ukuran medan
		var half_v := Vector2(21.0, 14.0)
		if main_node != null and main_node.has_method("get_arena_half"):
			var hv: Vector2 = main_node.get_arena_half()
			half_v = hv - Vector2(7.0, 7.0)
		global_position.x = clampf(global_position.x, -half_v.x, half_v.x)
		global_position.z = clampf(global_position.z, -half_v.y, half_v.y)
		var ground_y: float = 0.0
		if has_terrain:
			ground_y = main_node.get_ground_height(global_position.x, global_position.z)
		if global_position.y <= ground_y:
			var in_water: bool = false
			if main_node != null and main_node.has_method("is_water_at"):
				in_water = main_node.is_water_at(global_position.x, global_position.z)
			if in_water and not is_on_pad:
				# peti tenggelam di danau; Golden Crate dijatuhkan ulang oleh Main
				if main_node.has_method("on_crate_lost"):
					main_node.on_crate_lost(is_golden)
				queue_free()
				return
			global_position.y = ground_y
			velocity = Vector3.ZERO
			is_falling = false

func pick_up(by_unit: Node3D) -> void:
	if is_on_pad and pad_owner != null and pad_owner.has_method("remove_crate"):
		pad_owner.remove_crate(self)
	is_on_pad = false
	pad_owner = null
	is_carried = true
	is_falling = false
	velocity = Vector3.ZERO
	carrier = by_unit
	if _visual_root != null:
		_visual_root.rotation.y = 0.0
		_visual_root.position.y = 0.0

func drop_or_throw(drop_pos: Vector3, throw_vel: Vector3) -> void:
	is_carried = false
	carrier = null
	global_position = drop_pos
	velocity = throw_vel
	is_falling = true
