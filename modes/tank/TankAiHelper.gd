extends RefCounted
# TankAiHelper.gd — Logika AI taktis khusus BATTLE TANK (jarak tembak meriam, anti-tumpuk):
#   1. Jika HP Tank < 42% -> cari Repair Drop terdekat untuk memulihkan armor!
#   2. Jika Golden Overdrive Core aktif -> Slot 1 & 3 per tim merapat merebutnya.
#   3. Jaga jarak tembak meriam (15–22m): jika sudah ada musuh < 17m, serahkan ke AI tempur Unit.gd agar menembak rapi!
#   4. Di sub-aturan Siege: sebagian tank menggempur markas musuh terdekat dari jarak 18m.

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_pos: Vector3 = unit.global_position
	var my_team: int = int(unit.team)
	var slot: int = _squad_slot(unit, my_team)

	# 1. HP rendah (< 42%) -> cari Repair Drop terdekat!
	if unit.is_tank and float(unit.hp) < float(unit.max_hp) * 0.42:
		var rep_p: Vector3 = ctrl.find_nearest_repair(my_pos, 42.0)
		if rep_p != Vector3.ZERO:
			return {"active": true, "pos": rep_p, "stop_r": 1.8}

	# 2. Golden Overdrive Core aktif -> hanya Slot 1 & Slot 3 yang memburunya (tidak keroyokan)
	if ctrl.overdrive_active and (slot == 1 or slot == 3):
		var od_p: Vector3 = ctrl.overdrive_pos
		if my_pos.distance_to(od_p) < 42.0:
			return {"active": true, "pos": od_p, "stop_r": 1.8}

	# 3. Cek jarak musuh terdekat — jika sudah di jarak tembak meriam (< 17m), biarkan Unit.gd menembak & manuver!
	var nearest_en: Node3D = null
	var nearest_d: float = 9999.0
	for u in ctrl.get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and int(u.team) != my_team:
			var d: float = my_pos.distance_to(u.global_position)
			if d < nearest_d:
				nearest_d = d
				nearest_en = u
	if nearest_d < 17.5:
		return {"active": false}

	# 4. Mode Siege: Slot 2 & 3 menggempur markas musuh terdekat dari jarak meriam 18m
	if ctrl.rule_mode == "siege" and (slot == 2 or slot == 3) and ctrl.main_node != null:
		var best_b := Vector3.ZERO
		var best_bd: float = INF
		for t in range(4):
			if t == my_team or not bool(ctrl.main_node.team_alive[t]):
				continue
			var bxz: Vector2 = ctrl.main_node.base_xz(t)
			var bp := Vector3(bxz.x, ctrl.main_node.get_ground_height(bxz.x, bxz.y), bxz.y)
			var bd: float = my_pos.distance_to(bp)
			if bd < best_bd:
				best_bd = bd
				best_b = bp
		if best_b != Vector3.ZERO and best_bd > 19.0:
			var ang_b: float = float(slot) * 0.9
			return {"active": true, "pos": best_b + Vector3(cos(ang_b) * 16.0, 0.0, sin(ang_b) * 16.0), "stop_r": 4.0}

	# 5. Dekati musuh dari sudut menyebar hingga jarak tembak meriam ~16m
	if nearest_en != null and nearest_d > 22.0:
		var ang: float = float((my_team * 4 + slot) % 12) * (TAU / 12.0)
		return {"active": true, "pos": nearest_en.global_position + Vector3(cos(ang) * 15.0, 0.0, sin(ang) * 15.0), "stop_r": 4.5}

	return {"active": false}

static func _squad_slot(unit: Node3D, my_team: int) -> int:
	var tree: SceneTree = unit.get_tree()
	if tree == null:
		return 0
	var ids: Array = []
	for u in tree.get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and int(u.team) == my_team:
			ids.append(u.get_instance_id())
	ids.sort()
	var idx: int = ids.find(unit.get_instance_id())
	return (idx % 4) if idx >= 0 else 0
