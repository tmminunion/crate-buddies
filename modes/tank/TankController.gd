extends Node3D
# TankController.gd — Kontroler modular untuk BATTLE TANK (Perang 16 Mini Tank · 4v4v4v4).
# Fitur:
#   - Semua unit spawn & respawn langsung mengendarai Mini Tank lapis baja!
#   - Tank tetap bisa hancur (meledak & buddy keluar) lalu saat unit gugur ia respawn kembali naik Tank baru!
#   - Auto-reload meriam (jeda 1.6 dtk saat peluru habis) + Repair Drop (+120 HP) + Golden Overdrive Core (15 dtk).
#   - 2 sub-aturan: "duel" (target 20/30 tank hancur, markas kebal) atau "siege" (hancurkan markas 1500 HP).

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const TankAiHelper = preload("res://modes/tank/TankAiHelper.gd")

const MATCH_DURATION_SEC: float = 210.0
const RELOAD_TIME_SEC: float = 1.6
const MAX_REPAIRS: int = 4

var main_node: Node = null
var rule_mode: String = "duel"      # "duel" | "siege"
var target_kills: int = 20
var team_kills: Array = [0, 0, 0, 0]
var match_timer: float = MATCH_DURATION_SEC
var _ended: bool = false
var _pulse_t: float = 0.0

# Tracking unit yang sedang mengendarai tank agar saat tanknya pecah langsung tercatat!
var _was_tank: Dictionary = {}       # unit_id -> bool
var _reload_cd: Dictionary = {}      # unit_id -> float
var _overdrive_units: Dictionary = {} # unit_id -> float (sisa waktu overdrive)

# Repair Drops
var _repairs: Array = []             # [{pos, node}]
var _repair_spawn_t: float = 6.0

# Golden Overdrive Core
var overdrive_active: bool = false
var overdrive_pos: Vector3 = Vector3.ZERO
var _od_spawn_t: float = 18.0
var _od_node: Node3D = null

# HUD
var _hud_layer: CanvasLayer = null
var _score_labels: Array = []
var _timer_lbl: Label = null
var _status_lbl: Label = null

func setup(main_ref: Node, options: Dictionary) -> void:
	main_node = main_ref
	rule_mode = String(options.get("rule", "duel"))
	target_kills = clampi(int(options.get("target", 20)), 10, 60)
	team_kills = [0, 0, 0, 0]
	match_timer = MATCH_DURATION_SEC
	_ended = false
	_was_tank.clear()
	_reload_cd.clear()
	_overdrive_units.clear()
	_repairs.clear()
	overdrive_active = false
	_od_spawn_t = 18.0
	_repair_spawn_t = 5.0

	# Di mode Siege, tebalkan HP semua 4 markas menjadi 1500 HP agar duel meriam tank terasa epik!
	if rule_mode == "siege" and main_node != null:
		for t in range(4):
			main_node.base_hp[t] = 1500.0

	# Semua 16 unit awal langsung naik Mini Tank!
	for u in get_tree().get_nodes_in_group("units"):
		on_unit_spawned(u)

	_build_overdrive_visual()
	_build_hud()
	_update_hud()

	if main_node != null and main_node.has_method("show_banner"):
		var msg: String = "🪖 BATTLE TANK! HANCURKAN %d TANK LAWAN!" % target_kills if rule_mode == "duel" else "🪖 TANK SIEGE! HANCURKAN MARKAS LAWAN (1500 HP)!"
		main_node.show_banner(msg)

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return TankAiHelper.decide_target(self, unit)

func on_unit_spawned(unit: Node3D) -> void:
	if unit == null or not is_instance_valid(unit) or unit.is_dead:
		return
	var uid: int = unit.get_instance_id()
	if unit.has_method("equip_weapon"):
		unit.equip_weapon("tank")
	_was_tank[uid] = true
	_reload_cd.erase(uid)

func on_unit_died(victim: Node3D) -> void:
	if _ended or main_node == null or victim == null or not is_instance_valid(victim):
		return
	var vid: int = victim.get_instance_id()
	var still_tank: bool = bool(_was_tank.get(vid, false))
	_was_tank.erase(vid)
	_reload_cd.erase(vid)
	_overdrive_units.erase(vid)
	# Jika unit mati langsung tanpa sempat eject (mis. terkena ledakan fatal), catat skor di mode Duel
	if still_tank and rule_mode == "duel":
		_award_tank_kill(int(victim._last_attacker_team), int(victim.team), victim.global_position)

func _award_tank_kill(killer_team: int, victim_team: int, at_pos: Vector3) -> void:
	if _ended or killer_team < 0 or killer_team >= 4 or killer_team == victim_team:
		return
	team_kills[killer_team] = int(team_kills[killer_team]) + 1
	if killer_team == 0 and main_node.has_method("add_player_xp"):
		main_node.add_player_xp(35, at_pos + Vector3(0, 2.8, 0))
	_update_hud()
	if rule_mode == "duel" and int(team_kills[killer_team]) >= target_kills:
		_trigger_victory(killer_team)

func find_nearest_repair(from_pos: Vector3, max_d: float) -> Vector3:
	var best := Vector3.ZERO
	var best_d: float = max_d
	for r in _repairs:
		var p: Vector3 = r["pos"]
		var d: float = from_pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = p
	return best

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	_pulse_t += delta
	if rule_mode == "duel":
		match_timer = maxf(0.0, match_timer - delta)

	var units: Array = get_tree().get_nodes_in_group("units")
	for u in units:
		if not is_instance_valid(u) or u.is_dead:
			continue
		var uid: int = u.get_instance_id()
		# Deteksi saat tank baru saja hancur (eject buddy) -> catat skor tank hancur!
		if bool(_was_tank.get(uid, false)) and not bool(u.is_tank):
			_was_tank[uid] = false
			if rule_mode == "duel":
				_award_tank_kill(int(u._last_attacker_team), int(u.team), u.global_position)
				if _ended:
					return
		# Auto-reload meriam tank saat peluru habis (1.6 detik) atau instan saat Overdrive!
		if bool(u.is_tank):
			var od_left: float = float(_overdrive_units.get(uid, 0.0))
			if od_left > 0.0:
				_overdrive_units[uid] = maxf(0.0, od_left - delta)
				if int(u.ammo) < 6:
					u.ammo = 10
			elif int(u.ammo) <= 0:
				var cd: float = float(_reload_cd.get(uid, RELOAD_TIME_SEC)) - delta
				if cd <= 0.0:
					u.ammo = 8
					_reload_cd.erase(uid)
				else:
					_reload_cd[uid] = cd

	# Repair Drop spawn & pickup
	_repair_spawn_t -= delta
	if _repair_spawn_t <= 0.0 and _repairs.size() < MAX_REPAIRS:
		_repair_spawn_t = 9.0
		_spawn_repair_drop()
	for i in range(_repairs.size() - 1, -1, -1):
		var r: Dictionary = _repairs[i]
		var rn: Node3D = r["node"]
		if is_instance_valid(rn):
			rn.rotation.y += delta * 2.0
		var rp: Vector3 = r["pos"]
		var picked: bool = false
		for u in units:
			if is_instance_valid(u) and not u.is_dead and bool(u.is_tank) and float(u.hp) < float(u.max_hp) - 5.0:
				if u.global_position.distance_to(rp) < 3.6:
					u.hp = minf(float(u.max_hp), float(u.hp) + 120.0)
					if u == main_node._active_player and main_node.has_method("show_banner"):
						main_node.show_banner("🔧 REPAIR TANK! +120 ARMOR HP!")
					if main_node.has_method("play_sfx"):
						main_node.play_sfx("powerup", 0.7)
					picked = true
					break
		if picked:
			if is_instance_valid(rn):
				rn.queue_free()
			_repairs.remove_at(i)

	# Golden Overdrive Core spawn & pickup
	if not overdrive_active:
		_od_spawn_t -= delta
		if _od_spawn_t <= 0.0:
			_activate_overdrive_core()
	else:
		if _od_node != null and is_instance_valid(_od_node):
			_od_node.rotation.y += delta * 2.4
			_od_node.position.y = overdrive_pos.y + 1.4 + sin(_pulse_t * 4.0) * 0.3
		for u in units:
			if is_instance_valid(u) and not u.is_dead and bool(u.is_tank):
				if u.global_position.distance_to(overdrive_pos) < 3.8:
					_pickup_overdrive(u)
					break

	_update_hud()
	if rule_mode == "duel" and match_timer <= 0.0:
		_finish_by_timer()

func _spawn_repair_drop() -> void:
	var ang: float = randf() * TAU
	var rad: float = randf_range(10.0, 26.0)
	var x: float = cos(ang) * rad
	var z: float = sin(ang) * rad
	var gy: float = main_node.get_ground_height(x, z) if (main_node != null and main_node.has_method("get_ground_height")) else 0.0
	var p := Vector3(x, gy, z)
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.5, 1.1, 1.5)
	box.mesh = bm; box.position = Vector3(0, 0.8, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.94, 0.42); mat.emission_enabled = true
	mat.emission = Color(0.16, 0.90, 0.40); mat.emission_energy_multiplier = 1.8
	box.material_override = mat
	root.add_child(box)
	_repairs.append({"pos": p, "node": root})

func _build_overdrive_visual() -> void:
	_od_node = Node3D.new()
	_od_node.visible = false
	add_child(_od_node)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 1.05; sm.height = 2.1
	core.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.84, 0.16); mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.12); mat.emission_energy_multiplier = 3.0
	core.material_override = mat
	_od_node.add_child(core)

func _activate_overdrive_core() -> void:
	overdrive_active = true
	var gy: float = main_node.get_ground_height(0.0, 0.0) if main_node != null else 0.0
	overdrive_pos = Vector3(0.0, gy, 0.0)
	if _od_node != null:
		_od_node.position = overdrive_pos + Vector3(0, 1.4, 0)
		_od_node.visible = true
	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("⚡ GOLDEN OVERDRIVE CORE MUNCUL DI TENGAH ARENA!")

func _pickup_overdrive(u: Node3D) -> void:
	overdrive_active = false
	_od_spawn_t = 25.0
	if _od_node != null:
		_od_node.visible = false
	_overdrive_units[u.get_instance_id()] = 15.0
	u.hp = float(u.max_hp)
	u.ammo = 10
	var tn: String = TeamColors.short_name(int(main_node.team_color_idx[int(u.team)])).to_upper()
	if main_node.has_method("show_banner"):
		main_node.show_banner("⚡ TANK TIM %s AKTIFKAN GOLDEN OVERDRIVE (15 DTK)!" % tn)
	if main_node.has_method("play_sfx"):
		main_node.play_sfx("victory", 0.6)
	if int(u.team) == 0 and main_node.has_method("add_player_xp"):
		main_node.add_player_xp(50, u.global_position + Vector3(0, 2.8, 0))

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)

	var root := VBoxContainer.new()
	root.anchor_left = 0.5; root.anchor_right = 0.5; root.anchor_top = 0.0
	root.offset_left = -270; root.offset_right = 270; root.offset_top = 12; root.offset_bottom = 108
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 5)
	_hud_layer.add_child(root)

	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.09, 0.12, 0.90), 16, Color(0.94, 0.72, 0.20), 3, 4, 8))
	root.add_child(bar)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hb)

	_score_labels.clear()
	for t in range(4):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var col: Color = TeamColors.palette(cidx)["main"]
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", UiTheme.comic_box(col.darkened(0.45), 10, col, 2, 2, 6))
		var lbl := UiTheme.label("0", 14, Color(1, 1, 1), 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
		hb.add_child(pill)
		_score_labels.append(lbl)

	_timer_lbl = UiTheme.label("03:30" if rule_mode == "duel" else "SIEGE", 15, UiTheme.COL_GOLD, 5)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_status_lbl = UiTheme.label("", 13, Color(1.0, 0.88, 0.36), 4)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_status_lbl)

func _update_hud() -> void:
	for t in range(mini(4, _score_labels.size())):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var sn: String = TeamColors.short_name(cidx).to_upper()
		if rule_mode == "duel":
			(_score_labels[t] as Label).text = "🪖%s %d/%d" % [sn, int(team_kills[t]), target_kills]
		else:
			var bhp: int = int(maxf(0.0, float(main_node.base_hp[t]))) if main_node != null else 0
			(_score_labels[t] as Label).text = "🪖%s %d" % [sn, bhp]
	if _timer_lbl != null and rule_mode == "duel":
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]
	if _status_lbl != null:
		if overdrive_active:
			_status_lbl.text = "⚡ GOLDEN OVERDRIVE CORE AKTIF DI TENGAH ARENA!"
		else:
			_status_lbl.text = "Overdrive Core dalam %ds · Cari Kotak Repair Hijau (+120 HP)" % int(ceilf(maxf(0.0, _od_spawn_t)))

func _finish_by_timer() -> void:
	var best_t: int = 0
	var best_k: int = int(team_kills[0])
	for t in range(1, 4):
		if int(team_kills[t]) > best_k:
			best_k = int(team_kills[t])
			best_t = t
	_trigger_victory(best_t)

func _trigger_victory(winner_team: int) -> void:
	if _ended:
		return
	_ended = true
	var player_won: bool = (winner_team == 0)
	var widx: int = int(main_node.team_color_idx[winner_team]) if main_node != null else winner_team
	var wname: String = TeamColors.color_name(widx).to_upper()
	var title: String = "JUARA BATTLE TANK! (%d TANK)" % int(team_kills[0]) if player_won else "TIM %s JUARA BATTLE TANK!" % wname
	if player_won and main_node != null:
		VictoryShowcase.launch(main_node, TeamColors.palette(int(main_node.team_color_idx[0]))["main"], UiTheme.COL_GOLD, 4)
	if main_node != null and "stats" in main_node:
		main_node.stats.mode_result(int(team_kills[0]), {"tanks_destroyed": int(team_kills[0]), "rule": rule_mode})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
