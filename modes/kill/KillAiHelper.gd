extends RefCounted
# KillAiHelper.gd — Logika AI murni untuk Kill Mode (4v4v4v4 Elimination Race).
# Prioritas AI:
#   1. Saat 2× Hotspot aktif -> serbu area Hotspot untuk menggandakan poin kill.
#   2. Jika ada musuh dengan Killstreak >= 3 (bounty Shutdown +2) dalam jangkauan -> buru dia.
#   3. Jika tidak -> buru musuh terdekat agar aksi tembak-menembak nonstop tanpa diam di markas.

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var my_pos: Vector3 = unit.global_position
	var my_team: int = int(unit.team)

	# 1. Jika Golden 2× Hotspot aktif & unit agak jauh dari ring -> merapat ke Hotspot
	if ctrl.hotspot_active:
		var hs_pos: Vector3 = ctrl.hotspot_pos
		var d_hs: float = my_pos.distance_to(hs_pos)
		if d_hs > ctrl.HOTSPOT_RADIUS * 0.82:
			return {"active": true, "pos": hs_pos, "stop_r": ctrl.HOTSPOT_RADIUS * 0.55}

	# 2. Cari musuh: prioritaskan pemegang killstreak >= 3 (bounty Shutdown +2), lalu musuh terdekat
	var best_bounty: Node3D = null
	var best_bounty_d: float = 42.0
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

	if best_bounty != null:
		return {"active": true, "pos": best_bounty.global_position, "stop_r": 9.0}

	if nearest_enemy != null and nearest_d > 11.0:
		return {"active": true, "pos": nearest_enemy.global_position, "stop_r": 8.5}

	return {"active": false}
