extends RefCounted
# FlagsAiHelper.gd — Otak AI modular untuk Flags Battle (Capture The Flag 4 Tim).

static func compute_target(unit: Node3D, main_node: Node, flags: Array) -> Dictionary:
	if unit == null or not is_instance_valid(unit) or unit.is_dead or main_node == null:
		return {"active": false}
	var my_team: int = int(unit.team)
	var home_xz: Vector2 = main_node.base_xz(my_team)
	var home_p := Vector3(home_xz.x, main_node.get_ground_height(home_xz.x, home_xz.y), home_xz.y)

	# 1. Jika unit ini sedang membawa bendera musuh -> lari pulang ke markas sendiri!
	for f in flags:
		if int(f["state"]) == 1 and f["carrier"] == unit:
			return {"active": true, "pos": home_p, "stop_r": 2.0}

	# 2. Jika rekan setim sedang membawa bendera musuh -> kawal pembawa bendera!
	for f in flags:
		var c: Node3D = f["carrier"]
		if int(f["state"]) == 1 and c != null and is_instance_valid(c) and not c.is_dead and int(c.team) == my_team:
			var ang: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
			return {"active": true, "pos": c.global_position + Vector3(cos(ang) * 4.5, 0.0, sin(ang) * 4.5), "stop_r": 2.4}

	# 3. Jika bendera TIM SENDIRI sedang dicuri atau jatuh -> kejar untuk merebut / Return!
	if my_team < flags.size():
		var my_f: Dictionary = flags[my_team]
		if int(my_f["state"]) == 2:
			return {"active": true, "pos": my_f["pos"], "stop_r": 1.4}
		if int(my_f["state"]) == 1 and my_f["carrier"] != null and is_instance_valid(my_f["carrier"]):
			return {"active": true, "pos": (my_f["carrier"] as Node3D).global_position, "stop_r": 3.5}

	# 4. Unit penyerbu: cari bendera lawan terdekat yang ada di markas atau jatuh di tanah
	var best_p := Vector3.ZERO
	var best_d2: float = INF
	for f in flags:
		if int(f["owner"]) == my_team or int(f["state"]) == 1:
			continue
		var fp: Vector3 = f["pos"]
		var d2: float = unit.global_position.distance_squared_to(fp)
		if d2 < best_d2:
			best_d2 = d2
			best_p = fp
	if best_p != Vector3.ZERO and (String(unit.role) == "soldier" or best_d2 < 52.0 * 52.0):
		return {"active": true, "pos": best_p, "stop_r": 1.4}
	return {"active": false}
