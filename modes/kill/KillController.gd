extends Node3D
# KillController.gd — Kontroler modular untuk KILL MODE (4v4v4v4 Elimination Race).
# Fitur:
#   - 4 tim balapan eliminasi menuju target (25 / 40 / 60 kill) atau unggul saat waktu habis (3:30).
#   - Markas kebal, respawn cepat 3 detik (diatur via Main._respawn_delay()), unit langsung bersenjata.
#   - Killstreak Aura 3D (3 = Api, 5 = Amarah, 8 = Dewa) + Bonus SHUTDOWN (+2 kill) jika memutus streak.
#   - Golden 2× Kill Hotspot berkala di tengah arena (semua eliminasi di dalam ring bernilai 2×).
#   - HUD 4-tim real-time & VictoryShowcase 3D saat tim pemain menang.

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const KillAiHelper = preload("res://modes/kill/KillAiHelper.gd")

const HOTSPOT_RADIUS: float = 13.5
const HOTSPOT_COOLDOWN: float = 26.0
const HOTSPOT_DURATION: float = 16.0
const MATCH_DURATION_SEC: float = 210.0

var main_node: Node = null
var target_kills: int = 40
var team_kills: Array = [0, 0, 0, 0]
var match_timer: float = MATCH_DURATION_SEC
var _ended: bool = false

# Killstreak tracker: unit instance_id -> int
var _unit_streaks: Dictionary = {}
# 3D aura nodes attached to streaking units: unit instance_id -> MeshInstance3D
var _streak_auras: Dictionary = {}

# Golden 2× Kill Hotspot state
var hotspot_active: bool = false
var hotspot_pos: Vector3 = Vector3.ZERO
var _hotspot_timer: float = 14.0
var _hotspot_node: Node3D = null
var _hotspot_ring: MeshInstance3D = null
var _hotspot_beam: MeshInstance3D = null
var _pulse_t: float = 0.0

# HUD
var _hud_layer: CanvasLayer = null
var _score_labels: Array = []
var _timer_lbl: Label = null
var _hotspot_lbl: Label = null

func setup(main_ref: Node, options: Dictionary) -> void:
	main_node = main_ref
	target_kills = clampi(int(options.get("target_kills", 40)), 15, 100)
	team_kills = [0, 0, 0, 0]
	match_timer = MATCH_DURATION_SEC
	_ended = false
	_unit_streaks.clear()
	_streak_auras.clear()
	hotspot_active = false
	_hotspot_timer = 12.0

	_build_hotspot_visual()
	_build_hud()
	_arm_existing_units()
	_update_hud()

	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("KILL MODE! KEJAR %d ELIMINASI · RESPAWN 3 DTK!" % target_kills)

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null
	_streak_auras.clear()
	_unit_streaks.clear()

func _arm_existing_units() -> void:
	for u in get_tree().get_nodes_in_group("units"):
		on_unit_spawned(u)

func on_unit_spawned(unit: Node3D) -> void:
	if unit == null or not is_instance_valid(unit) or unit.is_dead:
		return
	var uid: int = unit.get_instance_id()
	_unit_streaks.erase(uid)
	_streak_auras.erase(uid)
	if unit.has_method("equip_weapon") and String(unit.weapon) == "none":
		unit.equip_weapon("pistol")
		unit.ammo = maxi(int(unit.ammo), 28)

func get_unit_streak(unit: Node3D) -> int:
	if unit == null or not is_instance_valid(unit):
		return 0
	return int(_unit_streaks.get(unit.get_instance_id(), 0))

func get_ai_target(unit: Node3D) -> Dictionary:
	return KillAiHelper.decide_target(self, unit)

func on_unit_died(victim: Node3D) -> void:
	if _ended or main_node == null or victim == null or not is_instance_valid(victim):
		return
	var vid: int = victim.get_instance_id()
	var victim_team: int = int(victim.team)
	var victim_streak: int = int(_unit_streaks.get(vid, 0))
	_unit_streaks.erase(vid)
	_streak_auras.erase(vid)

	var killer_team: int = int(victim._last_attacker_team)
	if killer_team < 0 or killer_team >= 4 or killer_team == victim_team:
		return

	# Cek apakah eliminasi terjadi di dalam Golden 2× Hotspot
	var in_hotspot: bool = hotspot_active and (
		Vector2(victim.global_position.x - hotspot_pos.x, victim.global_position.z - hotspot_pos.z).length() <= HOTSPOT_RADIUS
	)
	var pts: int = 2 if in_hotspot else 1
	var shutdown_bonus: int = 0
	if victim_streak >= 3:
		shutdown_bonus = 2
		pts += shutdown_bonus

	team_kills[killer_team] = int(team_kills[killer_team]) + pts

	# Naikkan streak unit tim pembunuh terdekat dengan korban
	var killer_unit: Node3D = _find_likely_killer(killer_team, victim.global_position)
	var new_streak: int = 0
	if killer_unit != null:
		var kid: int = killer_unit.get_instance_id()
		new_streak = int(_unit_streaks.get(kid, 0)) + 1
		_unit_streaks[kid] = new_streak
		_update_streak_aura(killer_unit, new_streak)
		# Isi ulang amunisi +10 tiap kill agar baku tembak jarak jauh tetap lancar tanpa tangan kosong
		if String(killer_unit.weapon) == "none" and killer_unit.has_method("equip_weapon"):
			killer_unit.equip_weapon("pistol")
		killer_unit.ammo = int(killer_unit.ammo) + 10

	# Umpan balik banner & XP
	var kname: String = TeamColors.short_name(int(main_node.team_color_idx[killer_team])).to_upper()
	if shutdown_bonus > 0:
		if main_node.has_method("show_banner"):
			main_node.show_banner("💥 SHUTDOWN! TIM %s PUTUS STREAK (+%d KILL)" % [kname, pts])
		if killer_team == 0 and main_node.has_method("add_player_xp"):
			main_node.add_player_xp(40, victim.global_position + Vector3(0, 2.8, 0))
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("explosion", 0.75)
	elif in_hotspot:
		if killer_team == 0:
			if main_node.has_method("show_banner"):
				main_node.show_banner("⚡ 2× HOTSPOT KILL! (+2 POIN)")
			if main_node.has_method("add_player_xp"):
				main_node.add_player_xp(30, victim.global_position + Vector3(0, 2.5, 0))
	elif new_streak == 3 or new_streak == 5 or new_streak == 8:
		var tag: String = "🔥 STREAK x3!" if new_streak == 3 else ("💀 ON FIRE x5!" if new_streak == 5 else "👑 UNSTOPPABLE x8!")
		if main_node.has_method("show_banner"):
			main_node.show_banner("%s TIM %s!" % [tag, kname])

	_update_hud()
	if int(team_kills[killer_team]) >= target_kills:
		_trigger_victory(killer_team)

func _find_likely_killer(killer_team: int, victim_pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = 9999.0
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead or int(u.team) != killer_team:
			continue
		var d: float = u.global_position.distance_to(victim_pos)
		if d < best_d:
			best_d = d
			best = u
	return best

func _update_streak_aura(unit: Node3D, streak: int) -> void:
	if streak < 3 or not is_instance_valid(unit):
		return
	var uid: int = unit.get_instance_id()
	var aura: MeshInstance3D = _streak_auras.get(uid, null)
	if aura == null or not is_instance_valid(aura):
		aura = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.05
		torus.outer_radius = 1.38
		aura.mesh = torus
		aura.rotation_degrees.x = 90.0
		aura.position = Vector3(0.0, 0.18, 0.0)
		unit.add_child(aura)
		_streak_auras[uid] = aura
	var col: Color = Color(1.0, 0.56, 0.10) if streak < 5 else (Color(1.0, 0.16, 0.34) if streak < 8 else Color(1.0, 0.88, 0.22))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura.material_override = mat

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	_pulse_t += delta
	match_timer = maxf(0.0, match_timer - delta)

	# Update siklus Golden 2× Kill Hotspot
	_hotspot_timer -= delta
	if _hotspot_timer <= 0.0:
		if not hotspot_active:
			_activate_hotspot()
		else:
			_deactivate_hotspot()

	if hotspot_active and _hotspot_ring != null and is_instance_valid(_hotspot_ring):
		_hotspot_ring.rotation.y += delta * 1.1
		var sc: float = 1.0 + sin(_pulse_t * 4.5) * 0.03
		_hotspot_ring.scale = Vector3(sc, 1.0, sc)

	_update_hud()

	if match_timer <= 0.0:
		_finish_by_timer()

func _activate_hotspot() -> void:
	hotspot_active = true
	_hotspot_timer = HOTSPOT_DURATION
	var rx: float = randf_range(-10.0, 10.0)
	var rz: float = randf_range(-10.0, 10.0)
	var gy: float = main_node.get_ground_height(rx, rz) if main_node.has_method("get_ground_height") else 0.0
	hotspot_pos = Vector3(rx, gy, rz)
	if _hotspot_node != null and is_instance_valid(_hotspot_node):
		_hotspot_node.global_position = hotspot_pos
		_hotspot_node.visible = true
	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("⚡ GOLDEN 2× HOTSPOT AKTIF DI TENGAH ARENA! (16 DTK)")
	if main_node != null and main_node.has_method("play_sfx"):
		main_node.play_sfx("powerup", 0.85)

func _deactivate_hotspot() -> void:
	hotspot_active = false
	_hotspot_timer = HOTSPOT_COOLDOWN
	if _hotspot_node != null and is_instance_valid(_hotspot_node):
		_hotspot_node.visible = false

func _build_hotspot_visual() -> void:
	_hotspot_node = Node3D.new()
	_hotspot_node.visible = false
	add_child(_hotspot_node)

	_hotspot_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = HOTSPOT_RADIUS - 0.55
	torus.outer_radius = HOTSPOT_RADIUS
	torus.rings = 16
	torus.ring_segments = 48
	_hotspot_ring.mesh = torus
	_hotspot_ring.rotation_degrees.x = 90.0
	_hotspot_ring.position = Vector3(0.0, 0.35, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.86, 0.16, 0.92)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.80, 0.14)
	rmat.emission_energy_multiplier = 2.8
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hotspot_ring.material_override = rmat
	_hotspot_node.add_child(_hotspot_ring)

	_hotspot_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = HOTSPOT_RADIUS
	cyl.bottom_radius = HOTSPOT_RADIUS
	cyl.height = 10.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	_hotspot_beam.mesh = cyl
	_hotspot_beam.position = Vector3(0.0, 5.0, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.84, 0.18, 0.16)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hotspot_beam.material_override = bmat
	_hotspot_node.add_child(_hotspot_beam)

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)

	var root := VBoxContainer.new()
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.anchor_top = 0.0
	root.offset_left = -260
	root.offset_right = 260
	root.offset_top = 12
	root.offset_bottom = 110
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(root)

	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.06, 0.14, 0.88), 16, Color(1.0, 0.28, 0.46), 3, 4, 8))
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
		var lbl := UiTheme.label("0/%d" % target_kills, 15, Color(1, 1, 1), 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
		hb.add_child(pill)
		_score_labels.append(lbl)

	_timer_lbl = UiTheme.label("03:30", 16, UiTheme.COL_GOLD, 5)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_hotspot_lbl = UiTheme.label("", 13, Color(1.0, 0.88, 0.24), 4)
	_hotspot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotspot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hotspot_lbl)

func _update_hud() -> void:
	for t in range(mini(4, _score_labels.size())):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var sn: String = TeamColors.short_name(cidx).to_upper()
		var lbl: Label = _score_labels[t]
		lbl.text = "%s %d/%d" % [sn, int(team_kills[t]), target_kills]
	if _timer_lbl != null:
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]
	if _hotspot_lbl != null:
		if hotspot_active:
			_hotspot_lbl.text = "⚡ 2× HOTSPOT AKTIF (%ds) — ELIMINASI DI RING = 2 POIN!" % int(ceilf(_hotspot_timer))
		else:
			_hotspot_lbl.text = "Hotspot 2× berikutnya dalam %ds" % int(ceilf(_hotspot_timer))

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
	var title: String = "MENANG KILL MODE! (%d KILL)" % int(team_kills[0]) if player_won else "TIM %s MENANG! (%d KILL)" % [wname, int(team_kills[winner_team])]

	if player_won and main_node != null:
		var pal: Dictionary = TeamColors.palette(int(main_node.team_color_idx[0]))
		VictoryShowcase.launch(main_node, pal["main"], UiTheme.COL_GOLD, 4)

	if main_node != null and "stats" in main_node:
		main_node.stats.mode_result(0, {"team_kills_own": int(team_kills[0]), "target_kills": target_kills})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
