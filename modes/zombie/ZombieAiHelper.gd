extends RefCounted
# ZombieAiHelper.gd — Logika AI taktis untuk mode ZOMBIE INFECTION.
# - Zombie (team == 1): memburu Survivor terdekat dengan sedikit variasi jalur agar tidak menumpuk kaku.
# - Survivor AI (team == 0): terbagi menjadi peran Penjaga Markas/Amunisi, Penyerang, dan Flanker/Perimeter.

static func _get_safe_base_pos(ctrl: Node, unit: Node3D) -> Vector3:
	var idx: int = abs(unit.get_instance_id()) % 4
	var angles: Array = [0.0, PI * 0.5, PI, PI * 1.5]
	var ang: float = float(angles[idx])
	var dist: float = 24.0
	var x: float = cos(ang) * dist
	var z: float = sin(ang) * dist
	if ctrl != null and ctrl.main_node != null and ctrl.main_node.has_method("base_xz"):
		var b2: Vector2 = ctrl.main_node.base_xz(0)
		var d2: Vector2 = ctrl.main_node.team_dir(0) if ctrl.main_node.has_method("team_dir") else Vector2(1, 0)
		var perp := Vector2(-d2.y, d2.x)
		var side: float = -1.0 if (abs(unit.get_instance_id()) % 2 == 0) else 1.0
		var pos2: Vector2 = b2 + d2 * 11.0 + perp * (side * 8.5)
		x = pos2.x
		z = pos2.y
	var y: float = unit.global_position.y
	if ctrl != null and ctrl.main_node != null and ctrl.main_node.has_method("get_ground_height"):
		y = ctrl.main_node.get_ground_height(x, z)
	return Vector3(clampf(x, -36.0, 36.0), y, clampf(z, -36.0, 36.0))

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_pos: Vector3 = unit.global_position
	var units: Array = ctrl.get_tree().get_nodes_in_group("units")

	# 1. ZOMBIE: kejar Survivor terdekat dengan offset kecil sesuai instance_id agar kawanan menyebar
	if int(unit.team) == 1:
		var best_s: Node3D = null
		var best_d: float = 9999.0
		for u in units:
			if is_instance_valid(u) and not u.is_dead and int(u.team) == 0:
				var d: float = my_pos.distance_to(u.global_position)
				if d < best_d:
					best_d = d
					best_s = u
		if best_s != null:
			var sid: int = abs(unit.get_instance_id())
			var spread_ang: float = float((sid % 8) - 4) * 0.22
			var offset := Vector3(cos(spread_ang), 0.0, sin(spread_ang)) * 1.4
			var tgt_pos: Vector3 = best_s.global_position + offset
			tgt_pos.x = clampf(tgt_pos.x, -38.0, 38.0)
			tgt_pos.z = clampf(tgt_pos.z, -38.0, 38.0)
			return {"active": true, "pos": tgt_pos, "stop_r": 1.1}
		return {"active": false}

	# Cari Zombie terdekat untuk cek ancaman
	var nearest_z: Node3D = null
	var nearest_zd: float = 9999.0
	for u in units:
		if is_instance_valid(u) and not u.is_dead and int(u.team) == 1:
			var d: float = my_pos.distance_to(u.global_position)
			if d < nearest_zd:
				nearest_zd = d
				nearest_z = u

	var role_slot: int = abs(unit.get_instance_id()) % 3
	var base_guard: Vector3 = _get_safe_base_pos(ctrl, unit)

	# 2. SURVIVOR GUARD / SUPPLIER (role_slot == 0): jaga markas/pos & ambil peti senjata bila tersedia
	if role_slot == 0:
		if nearest_z != null and nearest_zd < 7.5:
			var away: Vector3 = my_pos - nearest_z.global_position
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3(1, 0, 0)
			var retreat: Vector3 = my_pos + away.normalized() * 9.0
			retreat.x = clampf(retreat.x, -36.0, 36.0)
			retreat.z = clampf(retreat.z, -36.0, 36.0)
			return {"active": true, "pos": retreat, "stop_r": 2.0}

		if String(unit.weapon) == "pistol" and ctrl != null and ctrl.main_node != null and "_entities_root" in ctrl.main_node:
			var eroot: Node = ctrl.main_node._entities_root
			if eroot != null and is_instance_valid(eroot):
				var best_crate: Node3D = null
				var best_cd: float = 28.0
				for ch in eroot.get_children():
					if ch is Node3D and ch.has_method("collect_crate"):
						var cd: float = my_pos.distance_to((ch as Node3D).global_position)
						if cd < best_cd:
							best_cd = cd
							best_crate = ch as Node3D
				if best_crate != null:
					return {"active": true, "pos": best_crate.global_position, "stop_r": 1.4}

		if my_pos.distance_to(base_guard) > 4.0:
			return {"active": true, "pos": base_guard, "stop_r": 2.2}
		return {"active": false}

	# 3. SURVIVOR VANGUARD / ATTACKER (role_slot == 1): maju menekan zombie pada jarak aman (10m-16m)
	if role_slot == 1:
		if nearest_z != null:
			if nearest_zd < 8.5:
				var away_v: Vector3 = my_pos - nearest_z.global_position
				away_v.y = 0.0
				if away_v.length_squared() < 0.01:
					away_v = Vector3(-1, 0, 0)
				var back_v: Vector3 = my_pos + away_v.normalized() * 8.0
				back_v.x = clampf(back_v.x, -36.0, 36.0)
				back_v.z = clampf(back_v.z, -36.0, 36.0)
				return {"active": true, "pos": back_v, "stop_r": 2.0}
			if nearest_zd > 15.0:
				var to_z: Vector3 = nearest_z.global_position - my_pos
				to_z.y = 0.0
				var adv: Vector3 = nearest_z.global_position - to_z.normalized() * 12.0
				adv.x = clampf(adv.x, -36.0, 36.0)
				adv.z = clampf(adv.z, -36.0, 36.0)
				return {"active": true, "pos": adv, "stop_r": 2.5}
		return {"active": false}

	# 4. SURVIVOR PERIMETER / FLANKER (role_slot == 2): patroli sayap & menghindar jika zombie dekat (< 11m)
	if nearest_z != null and nearest_zd < 11.0:
		var away_f: Vector3 = my_pos - nearest_z.global_position
		away_f.y = 0.0
		if away_f.length_squared() < 0.01:
			away_f = Vector3(0, 0, 1)
		var flank_f: Vector3 = my_pos + away_f.normalized() * 12.0
		flank_f.x = clampf(flank_f.x, -36.0, 36.0)
		flank_f.z = clampf(flank_f.z, -36.0, 36.0)
		return {"active": true, "pos": flank_f, "stop_r": 2.0}

	var t_ang: float = Time.get_ticks_msec() * 0.0005 + float(abs(unit.get_instance_id()) % 6)
	var patrol_pos := Vector3(cos(t_ang) * 20.0, my_pos.y, sin(t_ang) * 20.0)
	if ctrl != null and ctrl.main_node != null and ctrl.main_node.has_method("get_ground_height"):
		patrol_pos.y = ctrl.main_node.get_ground_height(patrol_pos.x, patrol_pos.z)
	return {"active": true, "pos": patrol_pos, "stop_r": 2.5}
