extends RefCounted
# ZombieAiHelper.gd — Logika AI murni untuk mode ZOMBIE INFECTION.
# - Zombie (team == 1): buru Survivor (team == 0) terdekat tanpa henti!
# - Survivor AI (team == 0): jaga jarak & mundur menjauhi Zombie jika terlalu dekat (< 11m).

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_pos: Vector3 = unit.global_position
	var units: Array = ctrl.get_tree().get_nodes_in_group("units")

	if int(unit.team) == 1:
		# Zombie: kejar Survivor terdekat
		var best_s: Node3D = null
		var best_d: float = 9999.0
		for u in units:
			if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
				var d: float = my_pos.distance_to(u.global_position)
				if d < best_d:
					best_d = d
					best_s = u
		if best_s != null:
			return {"active": true, "pos": best_s.global_position, "stop_r": 1.2}
		return {"active": false}

	# Survivor: jika ada Zombie dalam radius 12m -> kabur ke arah berlawanan
	var nearest_z: Node3D = null
	var nearest_zd: float = 12.0
	for u in units:
		if is_instance_valid(u) and not u.is_dead and int(u.team) == 1:
			var d: float = my_pos.distance_to(u.global_position)
			if d < nearest_zd:
				nearest_zd = d
				nearest_z = u
	if nearest_z != null:
		var away: Vector3 = my_pos - nearest_z.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(1, 0, 0)
		var flee_pos: Vector3 = my_pos + away.normalized() * 14.0
		flee_pos.x = clampf(flee_pos.x, -38.0, 38.0)
		flee_pos.z = clampf(flee_pos.z, -38.0, 38.0)
		return {"active": true, "pos": flee_pos, "stop_r": 2.0}

	return {"active": false}
