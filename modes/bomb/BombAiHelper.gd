extends RefCounted
# BombAiHelper.gd — Otak AI modular khusus Bomb Mode dengan pembagian peran jelas agar tidak menumpuk:
#   - Slot 0 (CRAFTER / PERAKIT): selalu merakit senjata & menara dulu (delegasi ke AI dasar Unit.gd).
#   - Slot 1 (INTEL / PEMBURU BOM): 1 unit khusus per tim yang melacak & merebut posisi bom jatuh acak.
#   - Slot 2 (DEFENDER / PENJAGA): rakit senjata lalu jaga markas sendiri & prioritas utama DEFUSE.
#   - Slot 3 (STRIKER / PENGAWAL): rakit senjata dulu; setelah bersenjata baru mengawal/mencegat pembawa bom.

static func compute_target(unit: Node3D, main_node: Node, state: int, bomb_pos: Vector3, carrier: Node3D, planted_team: int, planter_team: int) -> Dictionary:
	# state: 0=RESPAWN, 1=GROUND, 2=CARRIED, 3=PLANTED
	if unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_team: int = int(unit.team)
	var is_armed: bool = (String(unit.weapon) != "none" and int(unit.ammo) > 0)
	var slot: int = _squad_slot(unit, my_team)

	# 0. Jika unit ini PEMBAWA BOM -> selalu langsung serbu markas musuh hidup terdekat!
	if state == 2 and unit == carrier:
		var tgt_base: Vector3 = _nearest_enemy_base(unit.global_position, my_team, main_node)
		if tgt_base != Vector3.ZERO:
			return {"active": true, "pos": tgt_base, "stop_r": 2.4}
		return {"active": false}

	# 1. BOM TERPASANG DI MARKAS SENDIRI -> Defender & Striker/Intel terdekat WAJIB pulang DEFUSE!
	if state == 3 and my_team == planted_team:
		if slot == 2 or slot == 1 or unit.global_position.distance_to(bomb_pos) < 34.0:
			return {"active": true, "pos": bomb_pos, "stop_r": 2.2}
		return {"active": false}

	# 2. PERAKIT SENJATA (Slot 0) -> selalu biarkan AI dasar Unit.gd kumpulkan peti & rakit senjata!
	if slot == 0:
		return {"active": false}

	# 3. DEFENDER (Slot 2) -> rakit senjata dulu; setelah bersenjata jaga markas sendiri dari pembawa bom lawan
	if slot == 2:
		if not is_armed:
			return {"active": false}
		if state == 2 and carrier != null and is_instance_valid(carrier) and int(carrier.team) != my_team:
			var home_p: Vector3 = _own_base_pos(my_team, main_node)
			if carrier.global_position.distance_to(home_p) < 28.0:
				return {"active": true, "pos": carrier.global_position, "stop_r": 6.5}
		var home_guard: Vector3 = _own_base_pos(my_team, main_node)
		if home_guard != Vector3.ZERO and unit.global_position.distance_to(home_guard) > 16.0:
			var ang_d: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
			return {"active": true, "pos": home_guard + Vector3(cos(ang_d) * 9.5, 0.0, sin(ang_d) * 9.5), "stop_r": 3.0}
		return {"active": false}

	# 4. INTEL / PEMBURU BOM (Slot 1) -> melacak & merebut bom jatuh acak (hanya 1 unit per tim!)
	if slot == 1:
		if state == 1:
			return {"active": true, "pos": bomb_pos, "stop_r": 1.2}
		if state == 3 and my_team == planter_team:
			var ang_i: float = float(unit.get_instance_id() % 8) * (TAU / 8.0)
			return {"active": true, "pos": bomb_pos + Vector3(cos(ang_i) * 8.5, 0.0, sin(ang_i) * 8.5), "stop_r": 2.6}
		if not is_armed:
			return {"active": false}
		if state == 2 and carrier != null and is_instance_valid(carrier) and int(carrier.team) != my_team:
			if unit.global_position.distance_to(carrier.global_position) < 30.0:
				return {"active": true, "pos": carrier.global_position, "stop_r": 6.5}
		return {"active": false}

	# 5. STRIKER / PENGAWAL (Slot 3) -> wajib rakit senjata dulu; tidak pernah maju tangan kosong!
	if not is_armed:
		return {"active": false}

	if state == 3 and my_team == planter_team:
		var ang_s: float = float(unit.get_instance_id() % 8) * (TAU / 8.0)
		return {"active": true, "pos": bomb_pos + Vector3(cos(ang_s) * 9.5, 0.0, sin(ang_s) * 9.5), "stop_r": 3.0}

	if state == 2 and carrier != null and is_instance_valid(carrier) and not carrier.is_dead:
		if int(carrier.team) == my_team:
			var ang_e: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
			var escort_p: Vector3 = carrier.global_position + Vector3(cos(ang_e) * 8.5, 0.0, sin(ang_e) * 8.5)
			if unit.global_position.distance_to(carrier.global_position) > 10.5:
				return {"active": true, "pos": escort_p, "stop_r": 3.0}
			return {"active": false}
		else:
			if unit.global_position.distance_to(carrier.global_position) < 26.0:
				return {"active": true, "pos": carrier.global_position, "stop_r": 7.0}

	return {"active": false}

# Membagi anggota tim yang hidup ke 4 slot tugas (0=Crafter, 1=Intel, 2=Defender, 3=Striker) secara stabil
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
	if idx < 0:
		return 0
	return idx % 4

static func _own_base_pos(my_team: int, main_node: Node) -> Vector3:
	if main_node == null:
		return Vector3.ZERO
	var bxz: Vector2 = main_node.base_xz(my_team)
	return Vector3(bxz.x, main_node.get_ground_height(bxz.x, bxz.y), bxz.y)

# Pilih markas musuh paling lemah: prioritas utama tim dengan anggota hidup paling sedikit (0/1/2),
# ditambah bobot penjaga dekat markas, lalu jarak terdekat sebagai penentu akhir!
static func _nearest_enemy_base(from_pos: Vector3, my_team: int, main_node: Node) -> Vector3:
	if main_node == null:
		return Vector3.ZERO
	var alive_cnt: Array = [0, 0, 0, 0]
	var guard_cnt: Array = [0, 0, 0, 0]
	var tree: SceneTree = main_node.get_tree()
	if tree != null:
		for u in tree.get_nodes_in_group("units"):
			if not is_instance_valid(u) or u.is_dead:
				continue
			var ut: int = int(u.team)
			if ut >= 0 and ut < 4:
				alive_cnt[ut] = int(alive_cnt[ut]) + 1
				var ub: Vector2 = main_node.base_xz(ut)
				if Vector2(u.global_position.x - ub.x, u.global_position.z - ub.y).length() < 22.0:
					guard_cnt[ut] = int(guard_cnt[ut]) + 1
	var best := Vector3.ZERO
	var best_score: float = INF
	for t in range(4):
		if t == my_team or not bool(main_node.team_alive[t]):
			continue
		var bxz: Vector2 = main_node.base_xz(t)
		var bp := Vector3(bxz.x, main_node.get_ground_height(bxz.x, bxz.y), bxz.y)
		var dist: float = from_pos.distance_to(bp)
		# Bobot: setiap anggota hidup +120, setiap penjaga dekat markas +65, jarak +1/m
		var score: float = float(alive_cnt[t]) * 120.0 + float(guard_cnt[t]) * 65.0 + dist
		if score < best_score:
			best_score = score
			best = bp
	return best
