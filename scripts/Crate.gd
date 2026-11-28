extends Node3D

var is_carried: bool = false
var is_on_pad: bool = false
var carrier: Node3D = null
var pad_owner: Node3D = null
var velocity: Vector3 = Vector3.ZERO
var is_falling: bool = true
var is_airdrop: bool = true

var _mesh: MeshInstance3D
var _chute_group: Node3D
var _target_ring: MeshInstance3D

func _ready() -> void:
	add_to_group("crates")
	_build_visual()

func _build_visual() -> void:
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.1, 1.1, 1.1)
	_mesh.mesh = box
	_mesh.position = Vector3(0, 0.55, 0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.76, 0.14)
	mat.roughness = 0.55
	mat.metallic = 0.08
	_mesh.material_override = mat
	add_child(_mesh)

	# Dark wooden trim bands for retro PS1 crate look
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.45, 0.25, 0.08)
	band_mat.roughness = 0.8

	for axis_rot in [0.0, PI * 0.5]:
		var band := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.14, 0.22, 1.14)
		band.mesh = bm
		band.position = Vector3(0, 0.55, 0)
		band.rotation.y = axis_rot
		band.material_override = band_mat
		add_child(band)

	# Parachute visual for airdrop crates
	_chute_group = Node3D.new()
	add_child(_chute_group)

	var canopy := MeshInstance3D.new()
	var csph := SphereMesh.new()
	csph.radius = 1.25
	csph.height = 1.1
	csph.is_hemisphere = true
	canopy.mesh = csph
	canopy.position = Vector3(0, 2.35, 0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.98, 0.96, 0.92)
	cmat.roughness = 0.7
	canopy.material_override = cmat
	_chute_group.add_child(canopy)

	var stripe := MeshInstance3D.new()
	var stbox := BoxMesh.new()
	stbox.size = Vector3(2.45, 0.26, 0.45)
	stripe.mesh = stbox
	stripe.position = Vector3(0, 2.55, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.22, 0.18)
	stripe.material_override = smat
	_chute_group.add_child(stripe)

	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.85, 0.85, 0.85)
	for cx in [-0.45, 0.45]:
		for cz in [-0.45, 0.45]:
			var cord := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.03
			cm.bottom_radius = 0.03
			cm.height = 1.45
			cord.mesh = cm
			cord.position = Vector3(cx, 1.72, cz)
			cord.material_override = cord_mat
			_chute_group.add_child(cord)

	# Ground drop-zone target ring
	_target_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.05
	_target_ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.85, 0.1, 0.85)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.75, 0.1)
	rmat.emission_energy_multiplier = 1.4
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ring.material_override = rmat
	add_child(_target_ring)

func _physics_process(delta: float) -> void:
	if is_carried:
		_set_airdrop_fx(false)
		return

	if is_falling or velocity.length_squared() > 0.01:
		var gravity := 9.5 if is_airdrop else 26.0
		velocity.y -= gravity * delta
		if is_airdrop:
			velocity.y = maxf(velocity.y, -7.5)
		global_position += velocity * delta
		if global_position.y <= 0.0:
			global_position.y = 0.0
			velocity = Vector3.ZERO
			is_falling = false
			is_airdrop = false
			_set_airdrop_fx(false)
			_play_land_bounce()
		else:
			_set_airdrop_fx(is_airdrop)
			if _target_ring != null and _target_ring.visible:
				_target_ring.global_position = Vector3(global_position.x, 0.08, global_position.z)
				var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.012) * 0.12
				_target_ring.scale = Vector3(pulse, 1.0, pulse)
	else:
		_set_airdrop_fx(false)

	# Keep inside arena bounds
	global_position.x = clampf(global_position.x, -21.0, 21.0)
	global_position.z = clampf(global_position.z, -14.0, 14.0)

func _set_airdrop_fx(vis: bool) -> void:
	if _chute_group != null:
		_chute_group.visible = vis
	if _target_ring != null:
		_target_ring.visible = vis

func _play_land_bounce() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.18, 0.82, 1.18), 0.08)
	tw.tween_property(self, "scale", Vector3.ONE, 0.12)

func pick_up(by_unit: Node3D) -> void:
	if is_on_pad and pad_owner != null and pad_owner.has_method("remove_crate"):
		pad_owner.remove_crate(self)
	is_on_pad = false
	pad_owner = null
	is_carried = true
	is_falling = false
	is_airdrop = false
	velocity = Vector3.ZERO
	carrier = by_unit
	_set_airdrop_fx(false)

func drop_or_throw(drop_pos: Vector3, throw_vel: Vector3) -> void:
	is_carried = false
	carrier = null
	is_airdrop = false
	global_position = drop_pos
	velocity = throw_vel
	is_falling = true
	_set_airdrop_fx(false)
