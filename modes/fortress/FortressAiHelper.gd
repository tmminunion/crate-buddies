extends RefCounted
# FortressAiHelper.gd — Logika AI murni untuk mode KUASAI BENTENG (3 Bendera Takluk/tim).
# Prioritas AI:
#   1. Jika sedang memanggul bendera timnya -> serbu benteng musuh terdekat yang belum ditanami bendera timnya.
#   2. Jika ada bendera timnya jatuh di dekatnya -> pungut untuk lanjut menyerang.
#   3. Jika benteng sendiri sedang dipasangi bendera musuh -> unit non-pembawa pulang untuk mencabut bendera musuh.
#   4. Jika masih ada stok bendera di benteng sendiri -> pulang ambil 1 bendera di rak benteng.
#   5. Jika semua 3 bendera sudah dibawa/tertanam -> kawal pembawa bendera atau jaga benteng sendiri.

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_team: int = int(unit.team)
	var my_pos: Vector3 = unit.global_position

	# 1. Sedang memanggul bendera tim sendiri -> cari benteng musuh terdekat yang belum ditanami tim ini
	var carried: Dictionary = ctrl.get_carried_banner(unit)
	if not carried.is_empty():
		var best_enemy: int = -1
		var best_d: float = 9999.0
		for t in range(4):
			if t == my_team:
				continue
			if ctrl.has_team_banner_on_fortress(my_team, t):
				continue
			var fp: Vector3 = ctrl.fortress_pos(t)
			var d: float = my_pos.distance_to(fp)
			if d < best_d:
				best_d = d
				best_enemy = t
		if best_enemy >= 0:
			return {"active": true, "pos": ctrl.fortress_pos(best_enemy), "stop_r": 3.2}

	# 2. Ada bendera tim sendiri yang jatuh di tanah -> pungut!
	var dropped_pos: Vector3 = ctrl.find_dropped_banner_pos(my_team, my_pos, 36.0)
	if dropped_pos != Vector3.ZERO:
		return {"active": true, "pos": dropped_pos, "stop_r": 1.6}

	# 3. Benteng sendiri sedang dipasangi bendera musuh -> pulang untuk mencabut!
	if ctrl.has_enemy_banner_on_fortress(my_team):
		var home_p: Vector3 = ctrl.fortress_pos(my_team)
		# Unit yang paling dekat atau role defender/medic memprioritaskan pulang mencabut
		if my_pos.distance_to(home_p) < 44.0 or String(unit.role) != "soldier":
			return {"active": true, "pos": home_p, "stop_r": 3.0}

	# 4. Masih ada stok bendera di rak benteng sendiri -> pulang ambil 1 bendera
	if ctrl.count_rack_banners(my_team) > 0 and ctrl.count_planted_by_team(my_team) < 3:
		var rack_p: Vector3 = ctrl.rack_pos(my_team)
		return {"active": true, "pos": rack_p, "stop_r": 2.2}

	# 5. Kawal pembawa bendera setim jika ada
	var ally_carrier: Node3D = ctrl.find_team_carrier(my_team)
	if ally_carrier != null and ally_carrier != unit:
		if my_pos.distance_to(ally_carrier.global_position) > 7.5:
			return {"active": true, "pos": ally_carrier.global_position, "stop_r": 5.5}

	return {"active": false}
