extends Node3D

var team: int = 0
var direction: Vector3 = Vector3.FORWARD
var speed: float = 24.0
var damage: float = 18.0
var splash_radius: float = 0.0
var lifetime: float = 2.2
var color: Color = Color(1.0, 0.9, 0.2)
var is_tank_shell: bool = false
var shooter_id: int = 0   # instance id penembak (atribusi kill/assist untuk ranking)

var _age: float = 0.0

func _ready() -> void:
	_build_visual()

func _is_net_guest() -> bool:
	return MabarNet.is_online() and (not MabarNet.is_host or MabarNet.is_spectator)

func _shooter() -> Node3D:
	if shooter_id == 0:
		return null
	var o: Object = instance_from_id(shooter_id)
	return o as Node3D if (o != null and is_instance_valid(o)) else null

func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0 if is_tank_shell else 1.6

	if is_tank_shell:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.22
		cyl.bottom_radius = 0.28
		cyl.height = 1.15
		mesh.mesh = cyl
		mesh.rotation.x = PI * 0.5
	elif splash_radius > 0.1:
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

	var prev_pos: Vector3 = global_position
	var next_pos: Vector3 = prev_pos + direction * speed * delta

	# 1. Cover Collision: Raycast against static obstacles (trees, rocks, containers, base covers on layer 2)
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, 2)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			global_position = hit["position"]
			_explode_and_damage(null)
			return

	global_position = next_pos

	# 2. Check hit on enemy units
	for unit in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(unit) or unit.is_dead:
			continue
		if unit.team == team:
			continue
		var hit_rad := 1.45 if unit.is_tank else 1.15
		var dist := Vector2(global_position.x - unit.global_position.x, global_position.z - unit.global_position.z).length()
		if dist < hit_rad:
			_explode_and_damage(unit)
			return

	# 3. Check hit on neutral arena NPCs (Cargo Bot, Center Boss, Scrap Thief)
	if team >= 0:
		for npc in get_tree().get_nodes_in_group("neutral_npcs"):
			if not is_instance_valid(npc) or npc.is_dead:
				continue
			var nrad := 1.65 if npc.npc_type == "boss" else 1.15
			var ndist := Vector2(global_position.x - npc.global_position.x, global_position.z - npc.global_position.z).length()
			if ndist < nrad:
				_explode_and_damage(npc)
				return

	# 4. Check hit on enemy Auto-Turrets
	for tur in get_tree().get_nodes_in_group("turrets"):
		if not is_instance_valid(tur) or tur.is_dead:
			continue
		if tur.team == team:
			continue
		var tdist := Vector2(global_position.x - tur.global_position.x, global_position.z - tur.global_position.z).length()
		if tdist < 1.25:
			_explode_and_damage(tur)
			return

	# 5. Check hit on enemy base
	if team >= 0:
		for base_node in get_tree().get_nodes_in_group("bases"):
			if not is_instance_valid(base_node):
				continue
			if base_node.get_meta("team", -1) == team:
				continue
			var bdist := Vector2(global_position.x - base_node.global_position.x, global_position.z - base_node.global_position.z).length()
			if bdist < 2.3:
				if not _is_net_guest():
					var main_node := get_tree().current_scene
					if main_node != null and main_node.has_method("damage_base"):
						main_node.damage_base(base_node.get_meta("team", 1), damage, team)
				_spawn_hit_fx()
				queue_free()
				return

	# 6. Terrain hill cover: steep hill blocks bullet; gentle slope glides smoothly
	var terrain_main := get_tree().current_scene
	if terrain_main != null and terrain_main.has_method("get_ground_height"):
		var gy: float = terrain_main.get_ground_height(global_position.x, global_position.z)
		if gy > global_position.y + 0.55:
			global_position.y = gy + 0.15
			_explode_and_damage(null)
			return
		global_position.y = maxf(global_position.y, gy + 0.72)

	# 7. Out of bounds
	var half_v := Vector2(24.0, 17.0)
	if terrain_main != null and terrain_main.has_method("get_arena_half"):
		half_v = terrain_main.get_arena_half()
	if absf(global_position.x) > half_v.x or absf(global_position.z) > half_v.y:
		queue_free()

func _explode_and_damage(direct_target: Node3D = null) -> void:
	var main_node := get_tree().current_scene
	var guest_only: bool = _is_net_guest()
	if splash_radius > 0.1:
		if not guest_only:
			for unit in get_tree().get_nodes_in_group("units"):
				if not is_instance_valid(unit) or unit.is_dead:
					continue
				if unit.team == team:
					continue
				var d := global_position.distance_to(unit.global_position)
				if d <= splash_radius:
					var falloff := 1.0 - clampf(d / (splash_radius + 0.5), 0.0, 0.55)
					var kb := 11.0 if is_tank_shell else 8.0
					unit.take_damage(damage * falloff, direction * kb, team, _shooter())
			if team >= 0:
				for npc in get_tree().get_nodes_in_group("neutral_npcs"):
					if not is_instance_valid(npc) or npc.is_dead:
						continue
					var dn := global_position.distance_to(npc.global_position)
					if dn <= splash_radius:
						var fn := 1.0 - clampf(dn / (splash_radius + 0.5), 0.0, 0.55)
						npc.take_damage(damage * fn, Vector3.ZERO, team)
			for tur in get_tree().get_nodes_in_group("turrets"):
				if not is_instance_valid(tur) or tur.is_dead or tur.team == team:
					continue
				var dt := global_position.distance_to(tur.global_position)
				if dt <= splash_radius:
					var ft := 1.0 - clampf(dt / (splash_radius + 0.5), 0.0, 0.55)
					tur.take_damage(damage * ft, Vector3.ZERO, team)
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("explosion", 1.5 if is_tank_shell else 0.0)
		if main_node != null and main_node.has_method("add_camera_shake"):
			main_node.add_camera_shake(0.65 if is_tank_shell else 0.38)
	elif direct_target != null:
		if not guest_only:
			if direct_target.is_in_group("units"):
				direct_target.take_damage(damage, direction * 3.5, team, _shooter())
			else:
				direct_target.take_damage(damage, direction * 3.5, team)
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("hit", -2.0)

	_spawn_hit_fx()
	queue_free()

func _spawn_hit_fx() -> void:
	var root := get_tree().current_scene
	if root == null:
		return

	# Core fireball sphere
	var fx := MeshInstance3D.new()
	var sph := SphereMesh.new()
	var rad := 2.0 if is_tank_shell else (1.4 if splash_radius > 0.1 else 0.45)
	sph.radius = rad
	sph.height = rad * 2.0
	fx.mesh = sph

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.10, 0.78)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.05)
	mat.emission_energy_multiplier = 0.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx.material_override = mat

	root.add_child(fx)
	fx.global_position = global_position

	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector3(1.5, 1.5, 1.5), 0.22)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(fx.queue_free)

	# Shockwave ring + flying low-poly debris for explosions
	if splash_radius > 0.1:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.65
		torus.outer_radius = 0.95
		ring.mesh = torus
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(1.0, 0.85, 0.3, 0.85)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.65, 0.1)
		rmat.emission_energy_multiplier = 0.8
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rmat
		root.add_child(ring)
		ring.global_position = Vector3(global_position.x, global_position.y - 0.5, global_position.z)

		var rtw := ring.create_tween()
		var end_scale := 3.8 if is_tank_shell else 2.6
		rtw.tween_property(ring, "scale", Vector3(end_scale, 1.0, end_scale), 0.28)
		rtw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.28)
		rtw.tween_callback(ring.queue_free)

		var debris_count := 8 if is_tank_shell else 5
		for i in range(debris_count):
			var d := MeshInstance3D.new()
			var db := BoxMesh.new()
			var sz := randf_range(0.22, 0.42)
			db.size = Vector3(sz, sz, sz)
			d.mesh = db
			var dmat := StandardMaterial3D.new()
			dmat.albedo_color = Color(1.0, randf_range(0.35, 0.85), 0.1)
			dmat.emission_enabled = true
			dmat.emission = dmat.albedo_color
			dmat.emission_energy_multiplier = 1.0
			d.material_override = dmat
			root.add_child(d)
			d.global_position = global_position

			var ang := randf() * TAU
			var dist := randf_range(1.6, 3.8 if is_tank_shell else 2.6)
			var target := global_position + Vector3(cos(ang) * dist, randf_range(0.8, 2.4), sin(ang) * dist)
			var dtw := d.create_tween()
			dtw.tween_property(d, "global_position", target, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			dtw.parallel().tween_property(d, "scale", Vector3(0.05, 0.05, 0.05), 0.32)
			dtw.tween_callback(d.queue_free)
