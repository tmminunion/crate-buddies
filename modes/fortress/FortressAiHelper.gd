extends RefCounted
# FortressAiHelper.gd — AI 4 peran untuk mode KUASAI BENTENG (anti-keroyokan & tidak maju tangan kosong):
#   - Slot 0 (CRAFTER): kumpulkan peti & rakit senjata dulu.
#   - Slot 1 (RUNNER / PENANAM): ambil bendera di rak benteng sendiri -> tanam di benteng lawan paling lemah!
#   - Slot 2 (DEFENDER / PENCABUT): rakit senjata dulu -> jaga benteng sendiri & cabut balik bendera musuh!
#   - Slot 3 (ESCORT): rakit senjata dulu -> kawal pembawa bendera dari jarak lebar (~8m).

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_team: int = int(unit.team)
	var my_pos: Vector3 = unit.global_position
	var is_armed: bool = (String(unit.weapon) != "none" and int(unit.ammo) > 0)
	var slot: int = _squad_slot(unit, my_team)

	# 1. Sedang memanggul bendera tim sendiri -> incar benteng musuh paling lemah yang belum ditanami!
	var carried: Dictionary = ctrl.get_carried_banner(unit)
	if not carried.is_empty():
		var best_enemy: int = _pick_weakest_enemy_fort(ctrl, my_team, my_pos)
		if best_enemy >= 0:
			return {"active": true, "pos": ctrl.fortress_pos(best_enemy), "stop_r": 3.5}

	# 2. Slot 0 (CRAFTER): selalu rakit senjata & menara dulu
	if slot == 0:
		return {"active": false}

	# 3. Slot 2 (DEFENDER): rakit senjata dulu, lalu cabut bendera musuh di benteng sendiri & berjaga
	if slot == 2:
		if not is_armed:
			return {"active": false}
		var home_p: Vector3 = ctrl.fortress_pos(my_team)
		if ctrl.has_enemy_banner_on_fortress(my_team):
			return {"active": true, "pos": home_p, "stop_r": 3.2}
		if my_pos.distance_to(home_p) > 15.0:
			var ang_d: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
			return {"active": true, "pos": home_p + Vector3(cos(ang_d) * 8.5, 0.0, sin(ang_d) * 8.5), "stop_r": 3.0}
		return {"active": false}

	# 4. Slot 1 (RUNNER / PENANAM): pungut bendera jatuh atau ambil di rak -> serbu benteng lawan
	if slot == 1:
		var dropped_pos: Vector3 = ctrl.find_dropped_banner_pos(my_team, my_pos, 38.0)
		if dropped_pos != Vector3.ZERO:
			return {"active": true, "pos": dropped_pos, "stop_r": 1.6}
		if ctrl.count_rack_banners(my_team) > 0 and ctrl.count_planted_by_team(my_team) < 3:
			return {"active": true, "pos": ctrl.rack_pos(my_team), "stop_r": 2.2}
		if ctrl.has_enemy_banner_on_fortress(my_team):
			return {"active": true, "pos": ctrl.fortress_pos(my_team), "stop_r": 3.2}
		return {"active": false}

	# 5. Slot 3 (ESCORT): wajib rakit senjata dulu, lalu kawal pembawa bendera dari jarak lebar
	if not is_armed:
		return {"active": false}
	var ally_carrier: Node3D = ctrl.find_team_carrier(my_team)
	if ally_carrier != null and ally_carrier != unit:
		if my_pos.distance_to(ally_carrier.global_position) > 9.5:
			var ang_e: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
			return {"active": true, "pos": ally_carrier.global_position + Vector3(cos(ang_e) * 8.0, 0.0, sin(ang_e) * 8.0), "stop_r": 3.0}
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

static func _pick_weakest_enemy_fort(ctrl: Node, my_team: int, from_pos: Vector3) -> int:
	var guard_cnt: Array = [0, 0, 0, 0]
	for u in ctrl.get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead:
			var ut: int = int(u.team)
			if ut >= 0 and ut < 4 and u.global_position.distance_to(ctrl.fortress_pos(ut)) < 18.0:
				guard_cnt[ut] = int(guard_cnt[ut]) + 1
	var best: int = -1
	var best_sc: float = INF
	for t in range(4):
		if t == my_team or ctrl.has_team_banner_on_fortress(my_team, t):
			continue
		var sc: float = from_pos.distance_to(ctrl.fortress_pos(t)) + float(guard_cnt[t]) * 60.0
		if sc < best_sc:
			best_sc = sc
			best = t
	return best
