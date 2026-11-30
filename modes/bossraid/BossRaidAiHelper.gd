extends RefCounted
# BossRaidAiHelper.gd — Logika AI tersebar untuk mode BOSS RAID 4v1.
# - Skuad AI (team 0): mengepung Mega Titan pada 3 sudut terpisah (120° antar anggota, jarak ~15m) agar tidak menumpuk.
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

	# Skuad AI (team 0): kepung Boss di 3 sudut terpisah (jarak tembak optimal 15m)
	var slot: int = int(unit.get_instance_id() % 3)
	var ang: float = float(slot) * (TAU / 3.0) + 0.5
	var orbit_p: Vector3 = boss.global_position + Vector3(cos(ang) * 15.5, 0.0, sin(ang) * 15.5)
	if unit.global_position.distance_to(orbit_p) > 4.5:
		return {"active": true, "pos": orbit_p, "stop_r": 2.8}
	return {"active": false}
