extends RefCounted
# SumoAiHelper.gd — Logika AI murni untuk mode SUMO KNOCKBACK.
# - Jika terlalu dekat pinggir ring -> segera lari ke pusat ring!
# - Jika aman -> seruduk musuh terdekat untuk mementalkannya keluar ring.

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var center: Vector3 = ctrl.ring_center
	var d_center: float = Vector2(unit.global_position.x - center.x, unit.global_position.z - center.z).length()
	if d_center > ctrl.ring_radius * 0.72:
		return {"active": true, "pos": center, "stop_r": 2.0}

	# Cari musuh terdekat di dalam ring untuk diseruduk
	var my_team: int = int(unit.team)
	var best_en: Node3D = null
	var best_d: float = 9999.0
	for u in ctrl.get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and int(u.team) != my_team:
			var d: float = unit.global_position.distance_to(u.global_position)
			if d < best_d:
				best_d = d
				best_en = u
	if best_en != null:
		return {"active": true, "pos": best_en.global_position, "stop_r": 1.4}

	return {"active": true, "pos": center, "stop_r": 3.0}
