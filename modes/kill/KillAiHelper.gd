extends RefCounted
# KillAiHelper.gd — Logika AI taktis untuk Kill Mode agar tembak-menembak menyebar & tidak keroyokan di 1 titik:
#   - Jika amunisi habis / tangan kosong -> kembalikan active=false agar AI kumpulkan peti & rakit senjata dulu!
#   - Slot 0 (CRAFTER / HEAVY): selalu kumpulkan peti & rakit senjata berat (Bazooka/Heavy/Tank).
#   - Slot 1 (HOTSPOT RAIDER): serbu tepi zona 2x Hotspot dengan sudut tersebar (radius ~9m) saat aktif.
#   - Slot 2 (FLANKER / BOUNTY): buru pemegang killstreak >= 3 dengan jarak tembak aman (~14m), tidak masuk melee.
#   - Slot 3 (ROAMER): cari duel jarak menengah (~13-16m); jika sudah ada musuh dalam jarak tembak (<16m), serahkan ke AI tempur Unit.gd!

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	# Jika tangan kosong atau peluru habis -> biarkan AI dasar Unit.gd cari peti & rakit senjata dulu!
	var is_armed: bool = (String(unit.weapon) != "none" and int(unit.ammo) > 0)
	if not is_armed:
		return {"active": false}

	var my_pos: Vector3 = unit.global_position
	var my_team: int = int(unit.team)
	var slot: int = _squad_slot(unit, my_team)

	# Slot 0: fokus rakit senjata berat / kontrol area alami (tidak ikut kerumunan)
	if slot == 0:
		return {"active": false}

	# Cari musuh terdekat + bounty streak
	var best_bounty: Node3D = null
	var best_bounty_d: float = 44.0
	var nearest_enemy: Node3D = null
	var nearest_d: float = 9999.0

	var units: Array = ctrl.get_tree().get_nodes_in_group("units")
	for u in units:
		if not is_instance_valid(u) or u.is_dead or int(u.team) == my_team:
			continue
		var d: float = my_pos.distance_to(u.global_position)
		var st: int = ctrl.get_unit_streak(u)
		if st >= 3 and d < best_bounty_d:
			best_bounty_d = d
			best_bounty = u
		if d < nearest_d:
			nearest_d = d
			nearest_enemy = u

	# Jika sudah berada dalam jarak tembak nyaman (< 15m dari musuh) -> jangan maju menumpuk! Biarkan Unit.gd menembak & strafe!
	if nearest_d < 15.0:
		return {"active": false}

	# Slot 1 & Slot 3: saat Golden 2x Hotspot aktif, merapat ke sisi berbeda di sekitar ring (bukan titik tengah yang sama)
	if ctrl.hotspot_active and (slot == 1 or slot == 3):
		var hs_pos: Vector3 = ctrl.hotspot_pos
		if my_pos.distance_to(hs_pos) > ctrl.HOTSPOT_RADIUS * 0.92:
			var ang: float = float(my_team) * (TAU / 4.0) + float(slot) * 0.65
			var rim_p: Vector3 = hs_pos + Vector3(cos(ang) * (ctrl.HOTSPOT_RADIUS * 0.62), 0.0, sin(ang) * (ctrl.HOTSPOT_RADIUS * 0.62))
			return {"active": true, "pos": rim_p, "stop_r": 3.5}

	# Slot 2: buru pemegang streak tinggi dari sisi samping (standoff 14m)
	if slot == 2 and best_bounty != null and best_bounty_d > 15.0:
		var ang_b: float = float(unit.get_instance_id() % 6) * (TAU / 6.0)
		var flank_p: Vector3 = best_bounty.global_position + Vector3(cos(ang_b) * 12.0, 0.0, sin(ang_b) * 12.0)
		return {"active": true, "pos": flank_p, "stop_r": 4.0}

	# Jika musuh masih sangat jauh (> 22m), mendekat hingga jarak tembak 15m dengan sudut menyebar
	if nearest_enemy != null and nearest_d > 22.0:
		var ang_s: float = float((my_team * 4 + slot) % 12) * (TAU / 12.0)
		var approach_p: Vector3 = nearest_enemy.global_position + Vector3(cos(ang_s) * 13.0, 0.0, sin(ang_s) * 13.0)
		return {"active": true, "pos": approach_p, "stop_r": 4.5}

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
