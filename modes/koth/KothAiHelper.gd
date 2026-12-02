extends RefCounted
# KothAiHelper.gd — Logika AI tersebar untuk mode KING OF THE HILL (anti-keroyokan):
#   - Jika tangan kosong / peluru habis -> rakit senjata dulu (active=false).
#   - Slot 0 (CRAFTER): fokus kumpulkan peti & rakit senjata berat.
#   - Slot 1, 2, 3 (bersenjata): merapat ke sudut tepi zona Mahkota sesuai kuadran tim masing-masing,
#     lalu saat sudah di dalam zona serahkan ke AI tempur Unit.gd agar baku tembak & strafe rapi!

static func decide_target(ctrl: Node, unit: Node3D) -> Dictionary:
	if ctrl == null or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return {"active": false}

	var is_armed: bool = (String(unit.weapon) != "none" and int(unit.ammo) > 0)
	if not is_armed:
		return {"active": false}

	var my_team: int = int(unit.team)
	var hp: Vector3 = ctrl.hill_pos
	var d: float = Vector2(unit.global_position.x - hp.x, unit.global_position.z - hp.z).length()

	# SERBU: zona dikuasai tim lain, atau ada tim lain hampir menang -> semua yang bersenjata masuk ke dalam zona
	var rush: bool = false
	var owner_t: int = int(ctrl._owner_team)
	if owner_t != -1 and owner_t != my_team:
		rush = true
	var leader: int = 0
	for t in range(4):
		if float(ctrl.team_scores[t]) > float(ctrl.team_scores[leader]):
			leader = t
	if leader != my_team and float(ctrl.team_scores[leader]) >= 40.0:
		rush = true
	if rush:
		if d > ctrl.HILL_RADIUS * 0.5:
			var a: float = float(int(unit.get_instance_id()) % 628) / 100.0
			var spot: Vector3 = hp + Vector3(cos(a), 0.0, sin(a)) * (ctrl.HILL_RADIUS * 0.4)
			return {"active": true, "pos": spot, "stop_r": 2.5}
		return {"active": false}

	var slot: int = _squad_slot(unit, my_team)
	if slot == 0:
		return {"active": false}
	if d > ctrl.HILL_RADIUS * 0.85:
		var ang: float = float(my_team) * (TAU / 4.0) + float(slot - 2) * 0.45
		var rim_p: Vector3 = hp + Vector3(cos(ang) * (ctrl.HILL_RADIUS * 0.58), 0.0, sin(ang) * (ctrl.HILL_RADIUS * 0.58))
		return {"active": true, "pos": rim_p, "stop_r": 3.0}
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
