extends RefCounted
# ZombieAiHelper.gd — Logika AI taktis untuk mode ZOMBIE INFECTION.
# - Zombie (team == 1): tiap TIPE punya cara berburu sendiri dan target dibagi rata (tidak ramai-ramai ke 1 survivor).
#     mummy  = pemburu seimbang (target terdekat)      pocong = pengincar survivor paling terpencil
#     runner = penyergap cepat dari sisi samping       brute  = tank lambat yang mengejar kelompok terpadat
# - Survivor AI (team == 0): peran tetap, tiap unit punya SEKTOR sendiri di sekeliling markas agar tersebar.
#     builder  = membangun barikade   supplier = mengambil peti senjata/amunisi
#     defender = bertahan di pos      attacker = menekan zombie dari jarak aman

const ARENA: float = 36.0

static func _clamp_pos(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -ARENA, ARENA), p.y, clampf(p.z, -ARENA, ARENA))

static func _ground(ctrl: Node, p: Vector3) -> Vector3:
	if ctrl != null and ctrl.main_node != null and ctrl.main_node.has_method("get_ground_height"):
		p.y = ctrl.main_node.get_ground_height(p.x, p.z)
	return p

static func _base_center(ctrl: Node) -> Vector2:
	if ctrl != null and ctrl.main_node != null and ctrl.main_node.has_method("base_xz"):
		return ctrl.main_node.base_xz(0)
	return Vector2.ZERO

# Titik pos sektor milik unit: sudut unik per survivor, radius sesuai peran
static func _sector_pos(ctrl: Node, unit: Node3D, radius: float) -> Vector3:
	var ang: float = float(unit.get_meta("zsector", 0.0))
	var c: Vector2 = _base_center(ctrl)
	# Pusat sektor digeser 10 m ke tengah arena agar cincin pos tidak terpotong tepi peta
	if c.length() > 1.0:
		c -= c.normalized() * 10.0
	var p := Vector3(c.x + cos(ang) * radius, unit.global_position.y, c.y + sin(ang) * radius)
	return _ground(ctrl, _clamp_pos(p))

# Menjauh dari semua zombie yang dekat (bobot makin dekat makin kuat); null bila aman
static func _flee_from(my_pos: Vector3, zombies: Array, radius: float, dist: float) -> Variant:
	var push := Vector3.ZERO
	for z in zombies:
		var d: Vector3 = my_pos - z.global_position
		d.y = 0.0
		var l: float = d.length()
		if l < radius:
			if l < 0.05:
				d = Vector3(1, 0, 0)
				l = 1.0
			push += d / l * (radius - l + 1.0)
	if push.length_squared() < 0.001:
		return null
	return _clamp_pos(my_pos + push.normalized() * dist)

# Tolak survivor lain yang terlalu rapat (anti-keroyokan antar survivor)
static func _separate(goal: Vector3, survivors: Array, me: Node3D) -> Vector3:
	var push := Vector3.ZERO
	var my_ang: float = float(me.get_meta("zsector", 0.0))
	for s in survivors:
		if s == me:
			continue
		var d: Vector3 = goal - s.global_position
		d.y = 0.0
		var l: float = d.length()
		if l < 6.0:
			if l < 0.05:
				d = Vector3(cos(my_ang), 0.0, sin(my_ang))
				l = 1.0
			push += d / l * (6.0 - l)
	return _clamp_pos(goal + push * 0.9)

static func _zkind(u: Node3D) -> String:
	return String(u.get_meta("zkind", "mummy"))

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_pos: Vector3 = unit.global_position
	var survivors: Array = []
	var zombies: Array = []
	for u in ctrl.get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead:
			if int(u.team) == 0:
				survivors.append(u)
			elif int(u.team) == 1:
				zombies.append(u)

	if int(unit.team) == 1:
		return _decide_zombie(ctrl, unit, my_pos, survivors)
	return _decide_survivor(ctrl, unit, my_pos, survivors, zombies)

# ---------------------------------------------------------------- ZOMBIE
static func _decide_zombie(ctrl: Node, unit: Node3D, my_pos: Vector3, survivors: Array) -> Dictionary:
	if survivors.is_empty():
		return {"active": false}
	var kind: String = _zkind(unit)
	var zid: int = unit.get_instance_id()
	var zt: Dictionary = ctrl._zt
	var cur_tid: int = int(zt.get(zid, 0))

	# Hitung berapa zombie lain yang sudah mengincar tiap survivor
	var load_cnt: Dictionary = {}
	for k in zt.keys():
		if int(k) != zid:
			var tid: int = int(zt[k])
			load_cnt[tid] = int(load_cnt.get(tid, 0)) + 1

	var best: Node3D = null
	var best_score: float = 1.0e9
	for s in survivors:
		var sid: int = s.get_instance_id()
		var d: float = my_pos.distance_to(s.global_position)
		var score: float = d
		if kind == "pocong":
			# Incar yang paling terpencil dari survivor lain
			var nn: float = 99.0
			for o in survivors:
				if o != s:
					nn = minf(nn, s.global_position.distance_to(o.global_position))
			score = d * 0.5 - nn * 1.2
		elif kind == "runner":
			# Sasar bagian belakang: builder / supplier lebih dulu
			var rl: String = String(s.get_meta("zrole", "attacker"))
			score = d - (9.0 if (rl == "builder" or rl == "supplier") else 0.0)
		elif kind == "brute":
			# Kejar pusat kelompok: survivor dengan tetangga terbanyak dalam 10 m
			var nb: int = 0
			for o in survivors:
				if o != s and s.global_position.distance_to(o.global_position) < 10.0:
					nb += 1
			score = d * 0.6 - float(nb) * 5.0
		score += float(int(load_cnt.get(sid, 0))) * 7.0   # sebar target antar zombie
		if sid == cur_tid:
			score -= 4.0   # sedikit lengket agar tidak plin-plan
		if score < best_score:
			best_score = score
			best = s
	if best == null:
		return {"active": false}
	zt[zid] = best.get_instance_id()

	var tpos: Vector3 = best.global_position
	var to_t: Vector3 = tpos - my_pos
	to_t.y = 0.0
	var goal: Vector3 = tpos
	if kind == "runner" and to_t.length() > 4.0:
		# Sergap dari samping: titik di sisi target (kiri/kanan sesuai id), bukan langsung dari depan
		var dir: Vector3 = to_t.normalized()
		var perp := Vector3(-dir.z, 0.0, dir.x) * (1.0 if (zid % 2 == 0) else -1.0)
		goal = tpos + perp * 5.0
	else:
		var spread_ang: float = float((zid % 8) - 4) * 0.22
		goal = tpos + Vector3(cos(spread_ang), 0.0, sin(spread_ang)) * 1.4
	return {"active": true, "pos": _clamp_pos(goal), "stop_r": 1.1}

# ---------------------------------------------------------------- SURVIVOR
static func _decide_survivor(ctrl: Node, unit: Node3D, my_pos: Vector3, survivors: Array, zombies: Array) -> Dictionary:
	var role: String = String(unit.get_meta("zrole", "defender"))
	var nearest_zd: float = 9999.0
	for z in zombies:
		nearest_zd = minf(nearest_zd, my_pos.distance_to(z.global_position))

	if role == "builder":
		# Menjauh jika zombie dekat; selain itu jalan ke titik bangun barikade berikutnya
		var fl: Variant = _flee_from(my_pos, zombies, 7.5, 9.0)
		if fl != null:
			return {"active": true, "pos": _ground(ctrl, fl), "stop_r": 2.0}
		var site: Variant = ctrl.get_build_site()
		if site is Vector3:
			var goal_b: Vector3 = site
			var c: Vector2 = _base_center(ctrl)
			var inward := Vector3(c.x - goal_b.x, 0.0, c.y - goal_b.z)
			if inward.length() > 0.1:
				goal_b += inward.normalized() * 3.2
			if my_pos.distance_to(goal_b) > 2.5:
				return {"active": true, "pos": _ground(ctrl, _clamp_pos(goal_b)), "stop_r": 1.8}
			return {"active": false}
		return _hold_post(ctrl, unit, my_pos, survivors, 12.0)

	if role == "supplier":
		var fl2: Variant = _flee_from(my_pos, zombies, 8.5, 10.0)
		if fl2 != null:
			return {"active": true, "pos": _ground(ctrl, fl2), "stop_r": 2.0}
		var need: bool = String(unit.weapon) == "pistol" or String(unit.weapon) == "none" or int(unit.ammo) < 8
		if need and ctrl.main_node != null and "_entities_root" in ctrl.main_node:
			var eroot: Node = ctrl.main_node._entities_root
			if eroot != null and is_instance_valid(eroot):
				var best_crate: Node3D = null
				var best_cd: float = 34.0
				for ch in eroot.get_children():
					if ch is Node3D and ch.has_method("collect_crate"):
						var cp: Vector3 = (ch as Node3D).global_position
						var cd: float = my_pos.distance_to(cp)
						# Jangan rebutan: lewati peti yang sudah lebih dekat ke supplier lain
						var taken: bool = false
						for o in survivors:
							if o != unit and String(o.get_meta("zrole", "")) == "supplier" and o.global_position.distance_to(cp) + 1.0 < cd:
								taken = true
								break
						if not taken and cd < best_cd:
							best_cd = cd
							best_crate = ch as Node3D
				if best_crate != null:
					return {"active": true, "pos": best_crate.global_position, "stop_r": 1.4}
		return _hold_post(ctrl, unit, my_pos, survivors, 17.0)

	if role == "attacker":
		# Pilih zombie yang paling dekat ke SEKTOR sendiri (bukan semua menyerbu 1 zombie)
		var sector: Vector3 = _sector_pos(ctrl, unit, 20.0)
		var tz: Node3D = null
		var tz_score: float = 9999.0
		for z in zombies:
			var sc: float = z.global_position.distance_to(sector) * 0.6 + my_pos.distance_to(z.global_position) * 0.4
			if sc < tz_score:
				tz_score = sc
				tz = z
		if tz == null:
			return _hold_post(ctrl, unit, my_pos, survivors, 20.0)
		if nearest_zd < 8.5:
			var fl3: Variant = _flee_from(my_pos, zombies, 9.5, 9.0)
			if fl3 != null:
				return {"active": true, "pos": _ground(ctrl, _separate(fl3, survivors, unit)), "stop_r": 2.0}
		if my_pos.distance_to(tz.global_position) > 15.0:
			var to_z: Vector3 = tz.global_position - my_pos
			to_z.y = 0.0
			var adv: Vector3 = tz.global_position - to_z.normalized() * 12.0
			return {"active": true, "pos": _ground(ctrl, _separate(_clamp_pos(adv), survivors, unit)), "stop_r": 2.5}
		return {"active": false}

	# defender (default): bertahan di pos dekat markas, mundur jika zombie menyerbu
	var fl4: Variant = _flee_from(my_pos, zombies, 6.5, 8.0)
	if fl4 != null:
		var back: Vector3 = fl4
		var c2: Vector2 = _base_center(ctrl)
		var off := Vector2(back.x - c2.x, back.z - c2.y)
		if off.length() > 16.0:
			off = off.normalized() * 16.0
			back = Vector3(c2.x + off.x, back.y, c2.y + off.y)
		return {"active": true, "pos": _ground(ctrl, back), "stop_r": 2.0}
	return _hold_post(ctrl, unit, my_pos, survivors, 11.0)

static func _hold_post(ctrl: Node, unit: Node3D, my_pos: Vector3, survivors: Array, radius: float) -> Dictionary:
	var post: Vector3 = _separate(_sector_pos(ctrl, unit, radius), survivors, unit)
	if my_pos.distance_to(post) > 3.0:
		return {"active": true, "pos": _ground(ctrl, post), "stop_r": 2.2}
	return {"active": false}
