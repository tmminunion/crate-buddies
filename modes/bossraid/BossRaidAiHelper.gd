extends RefCounted
# BossRaidAiHelper.gd — Logika AI murni untuk mode BOSS RAID 4v1.
# - Skuad AI (team 0): mengelilingi Mega Titan pada jarak tembak aman (~15m).
# - Mega Titan Boss (team 1): mengejar anggota skuad terdekat.

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var boss: Node3D = ctrl.boss_unit
	if boss == null or not is_instance_valid(boss) or boss.is_dead:
		return {"active": false}

	if unit == boss:
		var best_p: Node3D = null
		var best_d: float = 9999.0
		for u in ctrl.get_tree().get_nodes_in_group("units"):
			if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
				var d: float = boss.global_position.distance_to(u.global_position)
				if d < best_d:
					best_d = d
					best_p = u
		if best_p != null:
			return {"active": true, "pos": best_p.global_position, "stop_r": 7.5}
		return {"active": false}

	# Skuad AI (team 0): jaga jarak tembak optimal ~14m mengelilingi Boss
	var to_u: Vector3 = unit.global_position - boss.global_position
	to_u.y = 0.0
	var dist: float = to_u.length()
	if dist > 20.0 or dist < 9.5:
		var dir: Vector3 = to_u.normalized() if dist > 0.1 else Vector3(1, 0, 0)
		var orbit_p: Vector3 = boss.global_position + dir * 15.0
		return {"active": true, "pos": orbit_p, "stop_r": 2.5}
	return {"active": false}
