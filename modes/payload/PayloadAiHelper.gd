extends RefCounted
# PayloadAiHelper.gd — Logika AI murni untuk mode PAYLOAD ESCORT.
# Unit AI selalu merapat ke Kereta Emas untuk menariknya ke markas sendiri atau memblokir lawan.

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}
	var cp: Vector3 = ctrl.cart_pos
	var d: float = unit.global_position.distance_to(cp)
	if d > ctrl.ESCORT_RADIUS * 0.68:
		var ang: float = float(unit.get_instance_id() % 8) * (TAU / 8.0)
		return {"active": true, "pos": cp + Vector3(cos(ang) * 4.0, 0.0, sin(ang) * 4.0), "stop_r": 2.4}
	return {"active": false}
