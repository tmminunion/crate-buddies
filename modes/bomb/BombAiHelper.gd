extends RefCounted
# BombAiHelper.gd — Otak AI modular khusus Bomb Mode (terpisah dari Unit.gd & BombController.gd).
# Mengembalikan {"active": bool, "pos": Vector3, "stop_r": float} agar Unit.gd tetap ramping.

static func compute_target(unit: Node3D, main_node: Node, state: int, bomb_pos: Vector3, carrier: Node3D, planted_team: int, planter_team: int) -> Dictionary:
	# state: 0=RESPAWN, 1=GROUND, 2=CARRIED, 3=PLANTED
	if unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}
	var my_team: int = int(unit.team)

	# 1. BOM TERPASANG: Pemilik markas WAJIB pulang defuse, pemasang WAJIB jaga bom!
	if state == 3:
		if my_team == planted_team:
			# Semua anggota pemilik markas lari cepat ke bom untuk menjinakkan!
			return {"active": true, "pos": bomb_pos, "stop_r": 2.2}
		elif my_team == planter_team:
			# Tim pemasang berjaga mengelilingi bom (radius 7m)
			var ang: float = float(unit.get_instance_id() % 8) * (TAU / 8.0)
			var guard_p := bomb_pos + Vector3(cos(ang) * 7.5, 0.0, sin(ang) * 7.5)
			return {"active": true, "pos": guard_p, "stop_r": 2.4}
		else:
			# Tim lain tetap ikut menyerang area bom bila dekat (< 46m)
			if unit.global_position.distance_to(bomb_pos) < 46.0:
				return {"active": true, "pos": bomb_pos, "stop_r": 9.0}
			return {"active": false}

	# 2. BOM DIBAWA SESEORANG
	if state == 2 and carrier != null and is_instance_valid(carrier) and not carrier.is_dead:
		if unit == carrier:
			# Pembawa bom langsung menuju markas musuh hidup terdekat!
			var tgt_base: Vector3 = _nearest_enemy_base(unit.global_position, my_team, main_node)
			if tgt_base != Vector3.ZERO:
				return {"active": true, "pos": tgt_base, "stop_r": 2.5}
			return {"active": false}
		if int(carrier.team) == my_team:
			# Rekan setim mengawal pembawa bom (kecuali Medic yang sedang heal)
			var ang2: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
			var escort_p: Vector3 = carrier.global_position + Vector3(cos(ang2) * 4.8, 0.0, sin(ang2) * 4.8)
			return {"active": true, "pos": escort_p, "stop_r": 2.4}
		else:
			# Musuh mencegat pembawa bom jika cukup dekat (< 42m)
			if unit.global_position.distance_to(carrier.global_position) < 42.0:
				return {"active": true, "pos": carrier.global_position, "stop_r": 4.5}
			return {"active": false}

	# 3. BOM DI TANAH (TENGAH / JATUH): unit tempur langsung berebut bom!
	if state == 1:
		# Medic/Engineer tetap boleh ambil crate jika jauh, tapi Soldier atau unit terdekat (< 38m) wajib rebut bom
		var is_striker: bool = (String(unit.role) == "soldier") or (unit.global_position.distance_to(bomb_pos) < 38.0)
		if is_striker:
			return {"active": true, "pos": bomb_pos, "stop_r": 1.2}

	return {"active": false}

static func _nearest_enemy_base(from_pos: Vector3, my_team: int, main_node: Node) -> Vector3:
	if main_node == null:
		return Vector3.ZERO
	var best := Vector3.ZERO
	var best_d2: float = INF
	for t in range(4):
		if t == my_team or not bool(main_node.team_alive[t]):
			continue
		var bxz: Vector2 = main_node.base_xz(t)
		var bp := Vector3(bxz.x, main_node.get_ground_height(bxz.x, bxz.y), bxz.y)
		var d2: float = from_pos.distance_squared_to(bp)
		if d2 < best_d2:
			best_d2 = d2
			best = bp
	return best
