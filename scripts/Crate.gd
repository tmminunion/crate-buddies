extends Node3D

var is_carried: bool = false
var is_on_pad: bool = false
var is_golden: bool = false
var carrier: Node3D = null
var pad_owner: Node3D = null
var velocity: Vector3 = Vector3.ZERO
var is_falling: bool = true

var _mesh: MeshInstance3D
var _spin_phase: float = 0.0

func _ready() -> void:
	add_to_group("crates")
	_build_visual()

func _build_visual() -> void:
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.15, 1.15, 1.15) if is_golden else Vector3(1.1, 1.1, 1.1)
	_mesh.mesh = box
	_mesh.position = Vector3(0, 0.55, 0)

	var mat := StandardMaterial3D.new()
	if is_golden:
		mat.albedo_color = Color(1.0, 0.86, 0.15)
		mat.metallic = 0.65
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.72, 0.08)
		mat.emission_energy_multiplier = 1.1
	else:
		mat.albedo_color = Color(0.96, 0.76, 0.14)
		mat.roughness = 0.55
		mat.metallic = 0.08
	_mesh.material_override = mat
	add_child(_mesh)

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(1.0, 0.98, 0.75) if is_golden else Color(0.45, 0.25, 0.08)
	band_mat.roughness = 0.35 if is_golden else 0.8

	for axis_rot in [0.0, PI * 0.5]:
		var band := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.18, 0.22, 1.18) if is_golden else Vector3(1.14, 0.22, 1.14)
		band.mesh = bm
		band.position = Vector3(0, 0.55, 0)
		band.rotation.y = axis_rot
		band.material_override = band_mat
		add_child(band)

func _physics_process(delta: float) -> void:
	if is_golden and not is_carried and not is_on_pad:
		_spin_phase += delta * 2.2
		rotation.y = _spin_phase

	if is_carried:
		return

	if is_falling or velocity.length_squared() > 0.01:
		velocity.y -= 26.0 * delta
		global_position += velocity * delta
		if global_position.y <= 0.0:
			global_position.y = 0.0
			velocity = Vector3.ZERO
			is_falling = false

	global_position.x = clampf(global_position.x, -21.0, 21.0)
	global_position.z = clampf(global_position.z, -14.0, 14.0)

func pick_up(by_unit: Node3D) -> void:
	if is_on_pad and pad_owner != null and pad_owner.has_method("remove_crate"):
		pad_owner.remove_crate(self)
	is_on_pad = false
	pad_owner = null
	is_carried = true
	is_falling = false
	velocity = Vector3.ZERO
	carrier = by_unit

func drop_or_throw(drop_pos: Vector3, throw_vel: Vector3) -> void:
	is_carried = false
	carrier = null
	global_position = drop_pos
	velocity = throw_vel
	is_falling = true
