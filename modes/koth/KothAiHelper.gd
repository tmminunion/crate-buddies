extends RefCounted
# KothAiHelper.gd — Logika AI murni untuk mode KING OF THE HILL.
# Semua unit AI bergerak merebut & mempertahankan zona Mahkota Emas aktif.

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}
	var hp: Vector3 = ctrl.hill_pos
	var d: float = unit.global_position.distance_to(hp)
	# Jika di luar zona -> masuk ke zona; jika sudah di dalam zona -> biarkan AI bertempur bebas di dalam zona
	if d > ctrl.HILL_RADIUS * 0.72:
		var ang: float = float(unit.get_instance_id() % 12) * (TAU / 12.0)
		var slot_p: Vector3 = hp + Vector3(cos(ang) * 4.5, 0.0, sin(ang) * 4.5)
		return {"active": true, "pos": slot_p, "stop_r": 2.5}
	return {"active": false}
