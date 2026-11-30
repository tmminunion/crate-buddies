extends Node3D

const CrateModel: PackedScene = preload("res://assets/models/crate.glb")
const CrateGoldModel: PackedScene = preload("res://assets/models/crate_gold.glb")

# crate_type: "normal", "golden", "health", "shield", "turbo", "bomb", "weapon" (Supply Drop)
var crate_type: String = "normal"
var is_carried: bool = false
var is_on_pad: bool = false
var is_golden: bool = false
var carrier: Node3D = null
var pad_owner: Node3D = null
var velocity: Vector3 = Vector3.ZERO
var is_falling: bool = true
var net_cid: int = -1   # id peti untuk sinkron Mabar (diberikan Host)
var weapon_kind: String = "bazooka"   # isi peti senjata ("weapon"): pistol / bazooka / heavy
var _canopy: Node3D = null
var _flare: MeshInstance3D = null

var _bomb_armed: bool = false
var _bomb_timer: float = 0.0
var _bomb_beep_accum: float = 0.0
var _bomb_label: Label3D = null
var _bomb_flash_mats: Array[StandardMaterial3D] = []

var _visual_root: Node3D
var _badge_root: Node3D
var _aura_ring: MeshInstance3D
var _spin_phase: float = 0.0

func _ready() -> void:
	if is_golden and crate_type == "normal":
		crate_type = "golden"
	is_golden = (crate_type == "golden")
	add_to_group("crates")
	_build_visual()
	if crate_type == "weapon":
		_build_parachute_and_flare()

func is_instant_pickup() -> bool:
	return crate_type == "health" or crate_type == "shield" or crate_type == "turbo"

func is_armed_bomb() -> bool:
	return crate_type == "bomb" and _bomb_armed

func _build_visual() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	var scene: PackedScene = CrateGoldModel if crate_type == "golden" else CrateModel
	if scene != null:
		var inst := scene.instantiate()
		_visual_root.add_child(inst)
		if crate_type == "golden":
			_tint_crate(inst, Color(1.0, 0.85, 0.2), Color(1.0, 0.75, 0.12), 0.65)
		elif crate_type == "health":
			_tint_crate(inst, Color(0.92, 0.98, 0.94), Color(0.18, 0.92, 0.42), 0.45)
		elif crate_type == "shield":
			_tint_crate(inst, Color(0.22, 0.62, 0.95), Color(0.15, 0.88, 1.0), 0.50)
		elif crate_type == "turbo":
			_tint_crate(inst, Color(0.62, 0.24, 0.95), Color(0.92, 0.35, 1.0), 0.55)
		elif crate_type == "weapon":
			_tint_crate(inst, Color(0.95, 0.32, 0.14), Color(1.0, 0.55, 0.12), 0.6)
			_visual_root.scale = Vector3(1.3, 1.3, 1.3)
		elif crate_type == "bomb":
			# Disguised as normal wooden crate; collect materials so we can flash red when armed
			_collect_crate_mats(inst)
	else:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.1, 1.1, 1.1)
		mesh.mesh = box
		mesh.position = Vector3(0, 0.55, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.86, 0.15) if is_golden else Color(0.92, 0.68, 0.22)
		mesh.material_override = mat
		_visual_root.add_child(mesh)
		if crate_type == "bomb":
			_bomb_flash_mats.append(mat)

	# Floating 3D icon badge & aura ring for special crates
	if crate_type == "golden":
		_make_aura_ring(Color(1.0, 0.85, 0.15, 0.85), Color(1.0, 0.78, 0.1), 1.6)
	elif crate_type == "health":
		_make_aura_ring(Color(0.18, 0.96, 0.44, 0.85), Color(0.15, 0.95, 0.40), 1.5)
		_build_health_cross()
	elif crate_type == "shield":
		_make_aura_ring(Color(0.16, 0.88, 1.0, 0.85), Color(0.12, 0.85, 1.0), 1.5)
		_build_shield_emblem()
	elif crate_type == "turbo":
		_make_aura_ring(Color(0.92, 0.32, 1.0, 0.85), Color(0.90, 0.28, 1.0), 1.5)
		_build_turbo_emblem()
	elif crate_type == "weapon":
		_make_aura_ring(Color(1.0, 0.45, 0.12, 0.85), Color(1.0, 0.5, 0.1), 1.7)
		_build_weapon_badge()
	elif crate_type == "bomb":
		# Tiny sneaky red fuse tip on top (subtle clue for sharp players)
		var fuse := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.10
		fm.height = 0.20
		fuse.mesh = fm
		fuse.position = Vector3(0.0, 1.18, 0.0)
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.22, 0.15)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.2, 0.1)
		fmat.emission_energy_multiplier = 1.2
		fuse.material_override = fmat
		_visual_root.add_child(fuse)

func _make_aura_ring(albedo: Color, emissive: Color, energy: float) -> void:
	_aura_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.88
	_aura_ring.mesh = torus
	_aura_ring.position = Vector3(0, 0.08, 0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = albedo
	amat.emission_enabled = true
	amat.emission = emissive
	amat.emission_energy_multiplier = energy
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_ring.material_override = amat
	add_child(_aura_ring)

func _build_health_cross() -> void:
	_badge_root = Node3D.new()
	_badge_root.position = Vector3(0, 1.55, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.98, 0.45)
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0.95, 0.42)
	mat.emission_energy_multiplier = 1.4
	for sz in [Vector3(0.68, 0.22, 0.18), Vector3(0.22, 0.68, 0.18)]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = sz
		m.mesh = b
		m.material_override = mat
		_badge_root.add_child(m)
	_visual_root.add_child(_badge_root)

func _build_shield_emblem() -> void:
	_badge_root = Node3D.new()
	_badge_root.position = Vector3(0, 1.55, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.92, 1.0, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.88, 1.0)
	mat.emission_energy_multiplier = 1.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	sm.radial_segments = 12
	sm.rings = 8
	orb.mesh = sm
	orb.material_override = mat
	_badge_root.add_child(orb)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.44
	ring.mesh = tm
	ring.rotation.x = PI * 0.35
	ring.material_override = mat
	_badge_root.add_child(ring)
	_visual_root.add_child(_badge_root)

func _build_turbo_emblem() -> void:
	_badge_root = Node3D.new()
	_badge_root.position = Vector3(0, 1.55, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(0.96, 0.35, 1.0)
	mat.emission_energy_multiplier = 1.6
	var dia := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.42, 0.42)
	dia.mesh = bm
	dia.rotation_degrees = Vector3(45, 45, 0)
	dia.material_override = mat
	_badge_root.add_child(dia)
	_visual_root.add_child(_badge_root)

func _tint_crate(node: Node, albedo: Color, emissive: Color, energy: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src_mat := mi.mesh.surface_get_material(s)
				if src_mat is StandardMaterial3D and src_mat.resource_name.contains("CrateWood"):
					var dup := src_mat.duplicate() as StandardMaterial3D
					dup.albedo_color = albedo
					dup.emission_enabled = true
					dup.emission = emissive
					dup.emission_energy_multiplier = energy
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_tint_crate(child, albedo, emissive, energy)

func _collect_crate_mats(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src_mat := mi.mesh.surface_get_material(s)
				if src_mat is StandardMaterial3D:
					var dup := src_mat.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(s, dup)
					_bomb_flash_mats.append(dup)
	for child in node.get_children():
		_collect_crate_mats(child)

func arm_bomb(by_unit: Node3D) -> void:
	if crate_type != "bomb" or _bomb_armed:
		return
	_bomb_armed = true
	_bomb_timer = 1.85
	_bomb_beep_accum = 0.0
	if _bomb_label == null:
		_bomb_label = Label3D.new()
		_bomb_label.text = "BOM!"
		_bomb_label.position = Vector3(0, 1.85, 0)
		_bomb_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bomb_label.font_size = 52
		_bomb_label.outline_size = 10
		_bomb_label.modulate = Color(1.0, 0.25, 0.15)
		add_child(_bomb_label)
	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("play_sfx"):
		main_node.play_sfx("hit", 1.0)
	if by_unit != null and by_unit.get("is_player_controlled"):
		if main_node != null and main_node.has_method("show_banner"):
			main_node.show_banner("PRANK BOM! LEMPAR SEBELUM MELEDAK!")

func _detonate_bomb() -> void:
	var main_node := get_tree().current_scene
	var boom_pos := global_position + Vector3(0, 0.7, 0)

	# Release carrier reference cleanly before damage
	if is_carried and carrier != null and is_instance_valid(carrier):
		if carrier.get("carried_crate") == self:
			carrier.carried_crate = null
			if carrier.has_method("_update_visual_state"):
				carrier._update_visual_state()

	# Area damage & knockback to all nearby units
	var blast_r := 5.8
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		var u_pos: Vector3 = u.global_position
		var d: float = boom_pos.distance_to(u_pos)
		if d <= blast_r:
			var falloff: float = 1.0 - clampf(d / (blast_r + 0.6), 0.0, 0.55)
			var dir: Vector3 = u_pos - boom_pos
			dir.y = 0.0
			if dir.length_squared() < 0.01:
				dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
			u.take_damage(72.0 * falloff, dir.normalized() * 12.0)

	if main_node != null:
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("explosion", 2.0)
		if main_node.has_method("add_camera_shake"):
			main_node.add_camera_shake(0.65)
		if main_node.has_method("spawn_explosion_fx"):
			main_node.spawn_explosion_fx(boom_pos, 2.4, Color(1.0, 0.32, 0.08))
		elif main_node.has_method("_spawn_explosion"):
			main_node._spawn_explosion(boom_pos)
	queue_free()

func _physics_process(delta: float) -> void:
	if crate_type != "normal" and crate_type != "bomb":
		_spin_phase += delta * 2.5
		if not is_carried and not is_on_pad:
			_visual_root.rotation.y = _spin_phase
			_visual_root.position.y = absf(sin(_spin_phase * 1.5)) * 0.16
		else:
			_visual_root.position.y = 0.0
		if _badge_root != null:
			_badge_root.rotation.y = _spin_phase * 1.6
			_badge_root.position.y = 1.55 + sin(_spin_phase * 2.4) * 0.12
		if _aura_ring != null:
			_aura_ring.visible = (not is_carried and not is_falling)
			var pulse := 1.0 + sin(_spin_phase * 3.0) * 0.12
			_aura_ring.scale = Vector3(pulse, 1.0, pulse)

	if _bomb_armed:
		_bomb_timer -= delta
		_bomb_beep_accum += delta
		var flash_speed := 18.0 if _bomb_timer < 0.7 else 10.0
		var flash := sin(_bomb_timer * flash_speed) > 0.0
		for m in _bomb_flash_mats:
			m.emission_enabled = flash
			m.emission = Color(1.0, 0.12, 0.05)
			m.emission_energy_multiplier = 2.4 if flash else 0.0
		var swell := 1.0 + (1.85 - maxf(_bomb_timer, 0.0)) * 0.18 + (0.08 if flash else 0.0)
		_visual_root.scale = Vector3(swell, swell, swell)
		if _bomb_label != null:
			_bomb_label.text = "BOM! %.1f" % maxf(_bomb_timer, 0.0)
		var beep_interval := 0.22 if _bomb_timer < 0.7 else 0.42
		if _bomb_beep_accum >= beep_interval:
			_bomb_beep_accum = 0.0
			var main_node := get_tree().current_scene
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("switch", 1.5)
		if _bomb_timer <= 0.0:
			_detonate_bomb()
			return

	if is_carried:
		return

	var main_node := get_tree().current_scene
	var has_terrain: bool = main_node != null and main_node.has_method("get_ground_height")

	if is_falling or velocity.length_squared() > 0.01:
		if crate_type == "weapon" and is_falling:
			velocity.y = -5.5   # turun pelan dengan parasut
		else:
			velocity.y -= 26.0 * delta
		global_position += velocity * delta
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
				if main_node.has_method("on_crate_lost"):
					main_node.on_crate_lost(is_golden)
				queue_free()
				return
			global_position.y = ground_y
			velocity = Vector3.ZERO
			is_falling = false
			if _canopy != null:
				_canopy.queue_free()
				_canopy = null
			if crate_type == "weapon" and main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("drop", 2.0)

# Mabar: peti langsung mendarat (rekonsiliasi dari snapshot Host, tanpa animasi jatuh)
func land_instantly() -> void:
	is_falling = false
	velocity = Vector3.ZERO
	if _canopy != null and is_instance_valid(_canopy):
		_canopy.queue_free()
	_canopy = null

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

# ------------------------------------------------------------------ Supply Drop (peti senjata dari langit)
func _weapon_title() -> String:
	match weapon_kind:
		"pistol":
			return "PISTOL"
		"heavy":
			return "HEAVY CANNON"
	return "BAZOOKA"

func _build_weapon_badge() -> void:
	_badge_root = Node3D.new()
	_badge_root.position = Vector3(0, 1.9, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.1)
	mat.emission_energy_multiplier = 1.8
	var dia := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 0.5)
	dia.mesh = bm
	dia.rotation_degrees = Vector3(45, 45, 0)
	dia.material_override = mat
	_badge_root.add_child(dia)
	_visual_root.add_child(_badge_root)

	var lbl := Label3D.new()
	lbl.text = _weapon_title()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 56
	lbl.pixel_size = 0.012
	lbl.outline_size = 14
	lbl.modulate = Color(1.0, 0.9, 0.35)
	lbl.position = Vector3(0, 2.9, 0)
	add_child(lbl)

func _build_parachute_and_flare() -> void:
	# parasut (hilang saat mendarat)
	_canopy = Node3D.new()
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.5
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 6
	dome.mesh = sm
	dome.position = Vector3(0, 4.3, 0)
	dome.scale = Vector3(1.0, 0.7, 1.0)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.98, 0.94, 0.88)
	dm.emission_enabled = true
	dm.emission = Color(1.0, 0.5, 0.15)
	dm.emission_energy_multiplier = 0.7
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dome.material_override = dm
	_canopy.add_child(dome)
	for i in range(4):
		var a: float = float(i) * PI * 0.5 + PI * 0.25
		var rope := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.05, 3.0, 0.05)
		rope.mesh = rb
		rope.position = Vector3(cos(a) * 0.9, 2.7, sin(a) * 0.9)
		rope.rotation = Vector3(sin(a) * 0.3, 0.0, -cos(a) * 0.3)
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.95, 0.9, 0.8)
		rope.material_override = rm
		_canopy.add_child(rope)
	add_child(_canopy)

	# sinar penanda ke langit agar mudah dilihat dari jauh
	_flare = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.45
	cm.height = 70.0
	cm.radial_segments = 8
	_flare.mesh = cm
	_flare.position = Vector3(0, 35.0, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.55, 0.15, 0.22)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.5, 0.1)
	fm.emission_energy_multiplier = 1.2
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flare.material_override = fm
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flare)
