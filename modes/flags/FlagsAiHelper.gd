extends RefCounted
# FlagsAiHelper.gd — Otak AI modular untuk Flags Battle (4 peran agar mulus & tidak menumpuk):
#   - Slot 0 (CRAFTER): kumpulkan peti & rakit senjata dulu.
#   - Slot 1 (RUNNER / PENCURI): fokus mencuri bendera lawan paling lemah lalu lari pulang mencetak poin!
#   - Slot 2 (DEFENDER / PENJAGA): rakit senjata lalu jaga bendera sendiri & cegat pencuri lawan.
#   - Slot 3 (ESCORT / STRIKER): rakit senjata dulu, lalu kawal pembawa bendera setim dengan jarak lebar.

static func compute_target(unit: Node3D, main_node: Node, flags: Array, aggressive: bool = false) -> Dictionary:
	if unit == null or not is_instance_valid(unit) or unit.is_dead or main_node == null:
		return {"active": false}
	var my_team: int = int(unit.team)
	var is_armed: bool = (String(unit.weapon) != "none" and int(unit.ammo) > 0)
	var slot: int = _squad_slot(unit, my_team)
	var home_p: Vector3 = flags[my_team]["home_pos"] if my_team < flags.size() else Vector3.ZERO

	# 1. Jika unit ini sedang membawa bendera musuh -> langsung lari pulang ke halaman markas sendiri!
	for f in flags:
		if int(f["state"]) == 1 and f["carrier"] == unit:
			return {"active": true, "pos": home_p, "stop_r": 2.2}

	# 1b. Anti-macet: lama tidak ada bendera bergerak -> semua (kecuali penjaga slot 2) serbu bendera lawan
	if aggressive and slot != 2:
		var rush_p: Vector3 = _pick_best_enemy_flag(unit.global_position, my_team, main_node, flags)
		if rush_p != Vector3.ZERO:
			return {"active": true, "pos": rush_p, "stop_r": 1.4}

	# 2. Slot 0 (CRAFTER): biarkan AI dasar Unit.gd kumpulkan peti & rakit senjata/menara
	if slot == 0:
		return {"active": false}

	# 3. Slot 2 (DEFENDER): rakit senjata dulu; lalu jaga bendera sendiri / cegat pencuri / kembalikan bendera jatuh
	if slot == 2:
		if not is_armed:
			return {"active": false}
		if my_team < flags.size():
			var my_f: Dictionary = flags[my_team]
			if int(my_f["state"]) == 2:
				return {"active": true, "pos": my_f["pos"], "stop_r": 1.6}
			if int(my_f["state"]) == 1 and my_f["carrier"] != null and is_instance_valid(my_f["carrier"]):
				return {"active": true, "pos": (my_f["carrier"] as Node3D).global_position, "stop_r": 5.5}
		if home_p != Vector3.ZERO and unit.global_position.distance_to(home_p) > 13.5:
			var ang_d: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
			return {"active": true, "pos": home_p + Vector3(cos(ang_d) * 7.0, 0.0, sin(ang_d) * 7.0), "stop_r": 2.8}
		return {"active": false}

	# 4. Slot 1 (RUNNER / PENCURI): curi bendera lawan paling lemah (atau bendera jatuh terdekat)
	if slot == 1:
		var best_p: Vector3 = _pick_best_enemy_flag(unit.global_position, my_team, main_node, flags)
		if best_p != Vector3.ZERO:
			return {"active": true, "pos": best_p, "stop_r": 1.4}
		return {"active": false}

	# 5. Slot 3 (ESCORT / STRIKER): wajib rakit senjata dulu; setelah bersenjata kawal pembawa atau bantu curi
	if not is_armed:
		return {"active": false}

	for f in flags:
		var c: Node3D = f["carrier"]
		if int(f["state"]) == 1 and c != null and is_instance_valid(c) and not c.is_dead and int(c.team) == my_team:
			if unit.global_position.distance_to(c.global_position) > 9.5:
				var ang: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
				return {"active": true, "pos": c.global_position + Vector3(cos(ang) * 8.0, 0.0, sin(ang) * 8.0), "stop_r": 3.0}
			return {"active": false}

	# Jika bendera tim sendiri dicuri & dekat, bantu cegat
	if my_team < flags.size():
		var mf: Dictionary = flags[my_team]
		if int(mf["state"]) == 1 and mf["carrier"] != null and is_instance_valid(mf["carrier"]):
			var cp: Vector3 = (mf["carrier"] as Node3D).global_position
			if unit.global_position.distance_to(cp) < 32.0:
				return {"active": true, "pos": cp, "stop_r": 6.5}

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

# Pilih bendera lawan yang paling mudah dicuri (prioritas bendera jatuh atau markas lawan dengan penjaga paling sedikit)
static func _pick_best_enemy_flag(from_pos: Vector3, my_team: int, main_node: Node, flags: Array) -> Vector3:
	var guard_cnt: Array = [0, 0, 0, 0]
	var tree: SceneTree = main_node.get_tree()
	if tree != null:
		for u in tree.get_nodes_in_group("units"):
			if not is_instance_valid(u) or u.is_dead:
				continue
			var ut: int = int(u.team)
			if ut >= 0 and ut < 4 and ut < flags.size():
				if u.global_position.distance_to(flags[ut]["pos"]) < 18.0:
					guard_cnt[ut] = int(guard_cnt[ut]) + 1
	var best_p := Vector3.ZERO
	var best_score: float = INF
	for f in flags:
		var own: int = int(f["owner"])
		var st: int = int(f["state"])
		if own == my_team or st == 1:
			continue
		var fp: Vector3 = f["pos"]
		var dist: float = from_pos.distance_to(fp)
		var sc: float = dist + (0.0 if st == 2 else float(guard_cnt[own]) * 55.0)
		if sc < best_score:
			best_score = sc
			best_p = fp
	return best_p
