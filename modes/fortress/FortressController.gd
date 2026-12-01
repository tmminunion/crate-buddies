extends Node3D
# FortressController.gd — Kontroler modular untuk KUASAI BENTENG (Fortress Conquest).
# Aturan:
#   - 4 Tim, masing-masing punya 3 Bendera Takluk di rak benteng sendiri.
#   - Ambil bendera dari rak benteng sendiri -> bawa ke benteng lawan -> tahan 2.5 detik untuk MENANAM.
#   - Pemilik benteng bisa berdiri 2.5 detik di bentengnya sendiri untuk MENCABUT bendera lawan.
#   - Pembawa gugur -> bendera jatuh 10 detik (bisa dipungut rekan setim atau auto-kembali ke rak).
#   - Tim pertama yang menanam 3/3 bendera di 3 benteng lawan bersamaan (atau terbanyak saat waktu habis) MENANG!

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const FortressAiHelper = preload("res://modes/fortress/FortressAiHelper.gd")

const BANNERS_PER_TEAM: int = 3
const PICKUP_RADIUS: float = 5.2
const FORTRESS_RADIUS: float = 11.5
const PLANT_TIME_SEC: float = 2.5
const RECLAIM_TIME_SEC: float = 2.5
const DROP_RETURN_SEC: float = 10.0

var main_node: Node = null
var match_timer: float = 180.0
var _ended: bool = false
var _pulse_t: float = 0.0

# 12 bendera (3 per tim): {owner, slot, state: "rack"|"carried"|"dropped"|"planted", carrier, planted_on, drop_timer, node, cloth}
var _banners: Array = []
# Progres tanam per unit carrier: unit_id -> {target_fort, prog}
var _plant_prog: Dictionary = {}
# Progres cabut balik per benteng: fort_team -> float
var _reclaim_prog: Array = [0.0, 0.0, 0.0, 0.0]

# HUD
var _hud_layer: CanvasLayer = null
var _score_labels: Array = []
var _timer_lbl: Label = null
var _action_bar: ProgressBar = null
var _action_lbl: Label = null

func setup(main_ref: Node, options: Dictionary) -> void:
	main_node = main_ref
	match_timer = float(clampi(int(options.get("duration_sec", 180)), 90, 360))
	_ended = false
	_banners.clear()
	_plant_prog.clear()
	_reclaim_prog = [0.0, 0.0, 0.0, 0.0]

	_build_all_banners()
	_build_hud()
	_update_hud()

	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("KUASAI BENTENG! AMBIL BENDERA DI BENTENGMU & TANAM DI 3 BENTENG LAWAN!")

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return FortressAiHelper.decide_target(self, unit)

func fortress_pos(team_id: int) -> Vector3:
	if main_node == null:
		return Vector3.ZERO
	var b: Vector2 = main_node.base_xz(team_id)
	var gy: float = main_node.get_ground_height(b.x, b.y) if main_node.has_method("get_ground_height") else 0.0
	return Vector3(b.x, gy, b.y)

func rack_pos(team_id: int) -> Vector3:
	var fp: Vector3 = fortress_pos(team_id)
	var to_c := Vector3(-fp.x, 0.0, -fp.z)
	if to_c.length_squared() > 0.01:
		to_c = to_c.normalized()
	else:
		to_c = Vector3(1, 0, 0)
	var p: Vector3 = fp + to_c * 7.8
	if main_node != null and main_node.has_method("get_ground_height"):
		p.y = main_node.get_ground_height(p.x, p.z)
	return p

func _rack_slot_pos(team_id: int, slot: int) -> Vector3:
	var rp: Vector3 = rack_pos(team_id)
	var to_c := Vector3(-rp.x, 0.0, -rp.z).normalized()
	var perp := Vector3(-to_c.z, 0.0, to_c.x)
	var offset: float = float(slot - 1) * 1.9
	var p: Vector3 = rp + perp * offset
	if main_node != null and main_node.has_method("get_ground_height"):
		p.y = main_node.get_ground_height(p.x, p.z)
	return p

func _planted_slot_pos(fort_team: int, owner_team: int) -> Vector3:
	var fp: Vector3 = fortress_pos(fort_team)
	var angle: float = float(owner_team) * (TAU / 4.0) + 0.45
	var p: Vector3 = fp + Vector3(cos(angle) * 6.5, 0.0, sin(angle) * 6.5)
	if main_node != null and main_node.has_method("get_ground_height"):
		p.y = main_node.get_ground_height(p.x, p.z)
	return p

func _build_all_banners() -> void:
	for t in range(4):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var col: Color = TeamColors.palette(cidx)["main"]
		for s in range(BANNERS_PER_TEAM):
			var root := Node3D.new()
			add_child(root)
			# Tiang emas
			var pole := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.08
			pm.bottom_radius = 0.11
			pm.height = 4.2
			pole.mesh = pm
			pole.position = Vector3(0.0, 2.1, 0.0)
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color(0.95, 0.82, 0.30)
			pmat.metallic = 0.65
			pmat.roughness = 0.25
			pole.material_override = pmat
			root.add_child(pole)
			# Kain bendera bercahaya warna tim
			var cloth := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(1.85, 1.05, 0.10)
			cloth.mesh = cm
			cloth.position = Vector3(0.96, 3.55, 0.0)
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = col
			cmat.emission_enabled = true
			cmat.emission = col
			cmat.emission_energy_multiplier = 1.6
			cloth.material_override = cmat
			root.add_child(cloth)
			# Cincin cahaya bawah
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.65
			tm.outer_radius = 0.85
			ring.mesh = tm
			ring.rotation_degrees.x = 90.0
			ring.position = Vector3(0.0, 0.15, 0.0)
			var rmat := StandardMaterial3D.new()
			rmat.albedo_color = col
			rmat.emission_enabled = true
			rmat.emission = col
			rmat.emission_energy_multiplier = 2.0
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ring.material_override = rmat
			root.add_child(ring)

			root.global_position = _rack_slot_pos(t, s)
			_banners.append({
				"owner": t,
				"slot": s,
				"state": "rack",
				"carrier": null,
				"planted_on": -1,
				"drop_timer": 0.0,
				"node": root,
				"cloth": cloth,
			})

# ------------------------------------------------------------------ Helpers untuk AI & HUD
func get_carried_banner(unit: Node3D) -> Dictionary:
	for b in _banners:
		if String(b["state"]) == "carried" and b["carrier"] == unit:
			return b
	return {}

func has_team_banner_on_fortress(owner_team: int, fort_team: int) -> bool:
	for b in _banners:
		if int(b["owner"]) == owner_team and String(b["state"]) == "planted" and int(b["planted_on"]) == fort_team:
			return true
	return false

func has_enemy_banner_on_fortress(fort_team: int) -> bool:
	for b in _banners:
		if String(b["state"]) == "planted" and int(b["planted_on"]) == fort_team and int(b["owner"]) != fort_team:
			return true
	return false

func count_rack_banners(owner_team: int) -> int:
	var n: int = 0
	for b in _banners:
		if int(b["owner"]) == owner_team and String(b["state"]) == "rack":
			n += 1
	return n

func count_planted_by_team(owner_team: int) -> int:
	var n: int = 0
	for b in _banners:
		if int(b["owner"]) == owner_team and String(b["state"]) == "planted":
			n += 1
	return n

func find_dropped_banner_pos(owner_team: int, from_pos: Vector3, max_d: float) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var best_d: float = max_d
	for b in _banners:
		if int(b["owner"]) == owner_team and String(b["state"]) == "dropped":
			var p: Vector3 = (b["node"] as Node3D).global_position
			var d: float = from_pos.distance_to(p)
			if d < best_d:
				best_d = d
				best = p
	return best

func find_team_carrier(owner_team: int) -> Node3D:
	for b in _banners:
		if int(b["owner"]) == owner_team and String(b["state"]) == "carried":
			var c: Node3D = b["carrier"]
			if c != null and is_instance_valid(c) and not c.is_dead:
				return c
	return null

# ------------------------------------------------------------------ Loop Utama
func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	_pulse_t += delta
	match_timer = maxf(0.0, match_timer - delta)

	var units: Array = get_tree().get_nodes_in_group("units")
	var player_action_text: String = ""
	var player_action_pct: float = 0.0

	# 1. Update posisi & status 12 bendera
	for b in _banners:
		var node: Node3D = b["node"]
		var cloth: MeshInstance3D = b["cloth"]
		cloth.rotation.y = sin(_pulse_t * 5.0 + float(b["owner"]) + float(b["slot"])) * 0.22

		var st: String = String(b["state"])
		var owner_t: int = int(b["owner"])

		if st == "carried":
			var c: Node3D = b["carrier"]
			if c == null or not is_instance_valid(c) or c.is_dead:
				_drop_banner(b)
				continue
			node.global_position = c.global_position + Vector3(0.0, 2.85, 0.0)
			node.scale = Vector3(0.75, 0.75, 0.75)

			# Cek apakah pembawa berada di benteng lawan yang belum ditanami tim ini
			var target_fort: int = -1
			for ft in range(4):
				if ft == owner_t or has_team_banner_on_fortress(owner_t, ft):
					continue
				if c.global_position.distance_to(fortress_pos(ft)) <= FORTRESS_RADIUS:
					target_fort = ft
					break

			var cid: int = c.get_instance_id()
			if target_fort >= 0:
				var rec: Dictionary = _plant_prog.get(cid, {"fort": target_fort, "prog": 0.0})
				if int(rec["fort"]) != target_fort:
					rec = {"fort": target_fort, "prog": 0.0}
				rec["prog"] = float(rec["prog"]) + delta
				_plant_prog[cid] = rec
				if c == main_node._active_player:
					player_action_text = "MENANAM BENDERA DI BENTENG LAWAN..."
					player_action_pct = clampf(float(rec["prog"]) / PLANT_TIME_SEC, 0.0, 1.0)
				if float(rec["prog"]) >= PLANT_TIME_SEC:
					_plant_prog.erase(cid)
					_plant_banner(b, target_fort)
			else:
				_plant_prog.erase(cid)

		elif st == "rack":
			node.scale = Vector3.ONE
			node.global_position = _rack_slot_pos(owner_t, int(b["slot"]))
			# Cek unit setim yang lewat dekat rak & belum bawa bendera
			for u in units:
				if not is_instance_valid(u) or u.is_dead or int(u.team) != owner_t:
					continue
				if not get_carried_banner(u).is_empty():
					continue
				if u.global_position.distance_to(node.global_position) <= PICKUP_RADIUS:
					_pickup_banner(b, u)
					break

		elif st == "dropped":
			node.scale = Vector3(0.9, 0.9, 0.9)
			b["drop_timer"] = float(b["drop_timer"]) - delta
			if float(b["drop_timer"]) <= 0.0:
				_return_to_rack(b)
				continue
			for u in units:
				if not is_instance_valid(u) or u.is_dead or int(u.team) != owner_t:
					continue
				if not get_carried_banner(u).is_empty():
					continue
				if u.global_position.distance_to(node.global_position) <= PICKUP_RADIUS:
					_pickup_banner(b, u)
					break

		elif st == "planted":
			node.scale = Vector3(1.18, 1.18, 1.18)

	# 2. Cek mekanisme MENCABUT BALIK bendera musuh oleh pemilik benteng
	for ft in range(4):
		if not has_enemy_banner_on_fortress(ft):
			_reclaim_prog[ft] = 0.0
			continue
		var fp: Vector3 = fortress_pos(ft)
		var defender_here: bool = false
		var player_defending: bool = false
		for u in units:
			if not is_instance_valid(u) or u.is_dead or int(u.team) != ft:
				continue
			if u.global_position.distance_to(fp) <= FORTRESS_RADIUS:
				defender_here = true
				if u == main_node._active_player:
					player_defending = true
		if defender_here:
			_reclaim_prog[ft] = float(_reclaim_prog[ft]) + delta
			if player_defending and player_action_text == "":
				player_action_text = "MENCABUT BENDERA LAWAN DARI BENTENGMU..."
				player_action_pct = clampf(float(_reclaim_prog[ft]) / RECLAIM_TIME_SEC, 0.0, 1.0)
			if float(_reclaim_prog[ft]) >= RECLAIM_TIME_SEC:
				_reclaim_prog[ft] = 0.0
				_reclaim_one_enemy_banner(ft)
		else:
			_reclaim_prog[ft] = maxf(0.0, float(_reclaim_prog[ft]) - delta * 0.5)

	_update_action_hud(player_action_text, player_action_pct)
	_update_hud()

	# 3. Cek kondisi menang 3/3 bendera tertanam bersamaan
	for t in range(4):
		if count_planted_by_team(t) >= BANNERS_PER_TEAM:
			_trigger_victory(t)
			return

	if match_timer <= 0.0:
		_finish_by_timer()

func _pickup_banner(b: Dictionary, u: Node3D) -> void:
	b["state"] = "carried"
	b["carrier"] = u
	b["planted_on"] = -1
	if u == main_node._active_player and main_node.has_method("show_banner"):
		main_node.show_banner("🚩 BENDERA TAKLUK DIANGKAT! SERBU & TANAM DI BENTENG LAWAN!")
	if u == main_node._active_player and main_node.has_method("play_sfx"):
		main_node.play_sfx("powerup", 0.7)

func _drop_banner(b: Dictionary) -> void:
	b["state"] = "dropped"
	b["carrier"] = null
	b["drop_timer"] = DROP_RETURN_SEC
	var node: Node3D = b["node"]
	if main_node != null and main_node.has_method("get_ground_height"):
		node.global_position.y = main_node.get_ground_height(node.global_position.x, node.global_position.z)

func _return_to_rack(b: Dictionary) -> void:
	b["state"] = "rack"
	b["carrier"] = null
	b["planted_on"] = -1
	b["drop_timer"] = 0.0
	(b["node"] as Node3D).global_position = _rack_slot_pos(int(b["owner"]), int(b["slot"]))

func _plant_banner(b: Dictionary, target_fort: int) -> void:
	var owner_t: int = int(b["owner"])
	b["state"] = "planted"
	b["carrier"] = null
	b["planted_on"] = target_fort
	(b["node"] as Node3D).global_position = _planted_slot_pos(target_fort, owner_t)

	var oname: String = TeamColors.short_name(int(main_node.team_color_idx[owner_t])).to_upper()
	var fname: String = TeamColors.short_name(int(main_node.team_color_idx[target_fort])).to_upper()
	var cnt: int = count_planted_by_team(owner_t)
	if main_node.has_method("show_banner"):
		main_node.show_banner("🏰 TIM %s MENANAM BENDERA DI BENTENG %s! (%d/3)" % [oname, fname, cnt])
	if main_node.has_method("play_sfx"):
		main_node.play_sfx("build", 0.9)
	if owner_t == 0 and main_node.has_method("add_player_xp"):
		main_node.add_player_xp(60, fortress_pos(target_fort) + Vector3(0, 3.0, 0))

func _reclaim_one_enemy_banner(fort_team: int) -> void:
	for b in _banners:
		if String(b["state"]) == "planted" and int(b["planted_on"]) == fort_team and int(b["owner"]) != fort_team:
			var enemy_t: int = int(b["owner"])
			_return_to_rack(b)
			var fname: String = TeamColors.short_name(int(main_node.team_color_idx[fort_team])).to_upper()
			var ename: String = TeamColors.short_name(int(main_node.team_color_idx[enemy_t])).to_upper()
			if main_node.has_method("show_banner"):
				main_node.show_banner("🛡️ TIM %s MENCABUT BENDERA TIM %s DARI BENTENGNYA!" % [fname, ename])
			if fort_team == 0 and main_node.has_method("add_player_xp"):
				main_node.add_player_xp(45, fortress_pos(fort_team) + Vector3(0, 3.0, 0))
			return

# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)

	var root := VBoxContainer.new()
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.anchor_top = 0.0
	root.offset_left = -270
	root.offset_right = 270
	root.offset_top = 12
	root.offset_bottom = 120
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(root)

	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.08, 0.14, 0.88), 16, Color(1.0, 0.78, 0.22), 3, 4, 8))
	root.add_child(bar)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	bar.add_child(hb)

	_score_labels.clear()
	for t in range(4):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var col: Color = TeamColors.palette(cidx)["main"]
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", UiTheme.comic_box(col.darkened(0.45), 10, col, 2, 2, 6))
		var lbl := UiTheme.label("0/3", 15, Color(1, 1, 1), 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
		hb.add_child(pill)
		_score_labels.append(lbl)

	_timer_lbl = UiTheme.label("03:00", 16, UiTheme.COL_GOLD, 5)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_action_lbl = UiTheme.label("", 13, Color(1.0, 0.90, 0.30), 4)
	_action_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_lbl.visible = false
	root.add_child(_action_lbl)

	_action_bar = ProgressBar.new()
	_action_bar.custom_minimum_size = Vector2(260, 14)
	_action_bar.max_value = 1.0
	_action_bar.show_percentage = false
	_action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_bar.visible = false
	root.add_child(_action_bar)

func _update_action_hud(txt: String, pct: float) -> void:
	if _action_lbl == null or _action_bar == null:
		return
	var show_it: bool = (txt != "")
	_action_lbl.visible = show_it
	_action_bar.visible = show_it
	if show_it:
		_action_lbl.text = txt
		_action_bar.value = pct

func _update_hud() -> void:
	for t in range(mini(4, _score_labels.size())):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var sn: String = TeamColors.short_name(cidx).to_upper()
		var lbl: Label = _score_labels[t]
		lbl.text = "🏰%s %d/3" % [sn, count_planted_by_team(t)]
	if _timer_lbl != null:
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]

func _finish_by_timer() -> void:
	var best_t: int = 0
	var best_c: int = count_planted_by_team(0)
	for t in range(1, 4):
		var c: int = count_planted_by_team(t)
		if c > best_c:
			best_c = c
			best_t = t
	_trigger_victory(best_t)

func _trigger_victory(winner_team: int) -> void:
	if _ended:
		return
	_ended = true
	var player_won: bool = (winner_team == 0)
	var widx: int = int(main_node.team_color_idx[winner_team]) if main_node != null else winner_team
	var wname: String = TeamColors.color_name(widx).to_upper()
	var cnt: int = count_planted_by_team(winner_team)
	var title: String = "BENTENG DIKUASAI! (%d/3 BENDERA)" % cnt if player_won else "TIM %s KUASAI BENTENG! (%d/3)" % [wname, cnt]

	if player_won and main_node != null:
		var pal: Dictionary = TeamColors.palette(int(main_node.team_color_idx[0]))
		VictoryShowcase.launch(main_node, pal["main"], UiTheme.COL_GOLD, 4)

	if main_node != null and "stats" in main_node:
		main_node.stats.mode_result(count_planted_by_team(0), {"banners_planted": count_planted_by_team(0), "target": 3})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
