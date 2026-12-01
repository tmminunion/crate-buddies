extends Node3D
# SumoController.gd — Kontroler modular untuk SUMO KNOCKBACK (Ring Menyusut · Tanpa HP).

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const SumoAiHelper = preload("res://modes/sumo/SumoAiHelper.gd")

const START_RADIUS: float = 24.0
const MIN_RADIUS: float = 8.5
const SHRINK_DURATION: float = 60.0
const MATCH_DURATION_SEC: float = 75.0
const BUMP_DIST: float = 2.35
const BUMP_FORCE: float = 18.0

var main_node: Node = null
var ring_center: Vector3 = Vector3.ZERO
var ring_radius: float = START_RADIUS
var match_timer: float = MATCH_DURATION_SEC
var _elapsed: float = 0.0
var _ended: bool = false
var _bump_cd: Dictionary = {}

var _ring_node: Node3D = null
var _rim_mesh: MeshInstance3D = null
var _disc_mesh: MeshInstance3D = null

var _hud_layer: CanvasLayer = null
var _alive_labels: Array = []
var _timer_lbl: Label = null
var _radius_lbl: Label = null

func setup(main_ref: Node, _options: Dictionary) -> void:
	main_node = main_ref
	ring_radius = START_RADIUS
	match_timer = MATCH_DURATION_SEC
	_elapsed = 0.0
	_ended = false
	_bump_cd.clear()

	var gy: float = main_node.get_ground_height(0.0, 0.0) if (main_node != null and main_node.has_method("get_ground_height")) else 0.0
	ring_center = Vector3(0.0, gy, 0.0)

	# Teleport semua 16 unit ke dalam Ring Sumo & lengkapi Bazooka knockback
	var units: Array = get_tree().get_nodes_in_group("units")
	var total: int = maxi(1, units.size())
	var idx: int = 0
	for u in units:
		if not is_instance_valid(u) or u.is_dead:
			continue
		var ang: float = float(idx) * (TAU / float(total))
		var r: float = 12.5
		var ux: float = cos(ang) * r
		var uz: float = sin(ang) * r
		var uy: float = main_node.get_ground_height(ux, uz) if main_node.has_method("get_ground_height") else 0.0
		u.global_position = Vector3(ux, uy, uz)
		if u.has_method("equip_weapon"):
			u.equip_weapon("bazooka")
		idx += 1

	_build_ring_visual()
	_build_hud()
	_update_hud([4, 4, 4, 4])

	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("🥋 SUMO KNOCKBACK! DORONG LAWAN KELUAR RING SEBELUM MENYUSUT!")

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return SumoAiHelper.decide_target(self, unit)

func _build_ring_visual() -> void:
	_ring_node = Node3D.new()
	_ring_node.global_position = ring_center
	add_child(_ring_node)

	_disc_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.14
	cm.radial_segments = 48
	_disc_mesh.mesh = cm
	_disc_mesh.position = Vector3(0.0, 0.12, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.10, 0.72, 0.96, 0.24)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc_mesh.material_override = dmat
	_ring_node.add_child(_disc_mesh)

	_rim_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.02
	tm.rings = 16
	tm.ring_segments = 64
	_rim_mesh.mesh = tm
	_rim_mesh.rotation_degrees.x = 90.0
	_rim_mesh.position = Vector3(0.0, 0.35, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.98, 0.22, 0.68)
	rmat.emission_enabled = true
	rmat.emission = Color(0.98, 0.22, 0.68)
	rmat.emission_energy_multiplier = 3.0
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rim_mesh.material_override = rmat
	_ring_node.add_child(_rim_mesh)
	_apply_ring_scale()

func _apply_ring_scale() -> void:
	if _disc_mesh != null:
		_disc_mesh.scale = Vector3(ring_radius, 1.0, ring_radius)
	if _rim_mesh != null:
		_rim_mesh.scale = Vector3(ring_radius, ring_radius, 1.0)

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	_elapsed += delta
	match_timer = maxf(0.0, match_timer - delta)
	var t_norm: float = clampf(_elapsed / SHRINK_DURATION, 0.0, 1.0)
	ring_radius = lerpf(START_RADIUS, MIN_RADIUS, t_norm)
	_apply_ring_scale()

	var alive: Array = []
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		# Tanpa mati HP: isi penuh HP & amunisi Bazooka terus!
		u.hp = u.max_hp
		if String(u.weapon) == "bazooka":
			u.ammo = 8

		# Cek RING OUT
		var d2: float = Vector2(u.global_position.x - ring_center.x, u.global_position.z - ring_center.z).length()
		if d2 > ring_radius + 0.65:
			_ring_out(u)
			continue
		alive.append(u)

	# Knockback tabrakan jarak dekat antar tim
	for k in _bump_cd.keys():
		_bump_cd[k] = maxf(0.0, float(_bump_cd[k]) - delta)
	for i in range(alive.size()):
		var a: Node3D = alive[i]
		if not is_instance_valid(a) or a.is_dead:
			continue
		var aid: int = a.get_instance_id()
		if float(_bump_cd.get(aid, 0.0)) > 0.0:
			continue
		for j in range(i + 1, alive.size()):
			var b: Node3D = alive[j]
			if not is_instance_valid(b) or b.is_dead or int(a.team) == int(b.team):
				continue
			var diff: Vector3 = b.global_position - a.global_position
			diff.y = 0.0
			if diff.length() <= BUMP_DIST and diff.length_squared() > 0.001:
				var dir: Vector3 = diff.normalized()
				b.take_damage(1.0, dir * BUMP_FORCE, int(a.team))
				a.take_damage(1.0, -dir * BUMP_FORCE, int(b.team))
				_bump_cd[aid] = 0.45
				_bump_cd[b.get_instance_id()] = 0.45
				break

	# Hitung tim tersisa
	var counts: Array = [0, 0, 0, 0]
	for u in alive:
		if is_instance_valid(u) and not u.is_dead:
			var t: int = int(u.team)
			if t >= 0 and t < 4:
				counts[t] = int(counts[t]) + 1

	_update_hud(counts)

	var teams_left: Array = []
	for t in range(4):
		if int(counts[t]) > 0:
			teams_left.append(t)

	if teams_left.size() == 1:
		_trigger_victory(int(teams_left[0]))
		return
	elif teams_left.is_empty():
		_trigger_victory(0)
		return
	if match_timer <= 0.0:
		var best_t: int = 0
		var best_c: int = int(counts[0])
		for t in range(1, 4):
			if int(counts[t]) > best_c:
				best_c = int(counts[t])
				best_t = t
		_trigger_victory(best_t)

func _ring_out(u: Node3D) -> void:
	var ut: int = int(u.team)
	u.is_dead = true
	if main_node != null and main_node.has_method("play_sfx"):
		main_node.play_sfx("explosion", 0.65)
	if ut != 0 and main_node != null and main_node.has_method("add_player_xp"):
		main_node.add_player_xp(30, u.global_position + Vector3(0, 2.5, 0))
	if u == main_node._active_player and main_node.has_method("show_banner"):
		main_node.show_banner("💥 RING OUT! KAMU TERLEMPAR KELUAR RING!")
	if main_node != null and main_node.has_method("on_unit_died"):
		main_node.on_unit_died(u)
	u.queue_free()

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
	root.offset_bottom = 108
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(root)

	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.06, 0.08, 0.16, 0.90), 16, Color(0.20, 0.94, 1.0), 3, 4, 8))
	root.add_child(bar)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hb)

	_alive_labels.clear()
	for t in range(4):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var col: Color = TeamColors.palette(cidx)["main"]
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", UiTheme.comic_box(col.darkened(0.45), 10, col, 2, 2, 6))
		var lbl := UiTheme.label("4", 15, Color(1, 1, 1), 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
		hb.add_child(pill)
		_alive_labels.append(lbl)

	_timer_lbl = UiTheme.label("01:15", 16, UiTheme.COL_GOLD, 5)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_radius_lbl = UiTheme.label("", 13, Color(0.98, 0.40, 0.78), 4)
	_radius_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radius_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_radius_lbl)

func _update_hud(counts: Array) -> void:
	for t in range(mini(4, _alive_labels.size())):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var sn: String = TeamColors.short_name(cidx).to_upper()
		(_alive_labels[t] as Label).text = "🥋%s %d" % [sn, int(counts[t])]
	if _timer_lbl != null:
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]
	if _radius_lbl != null:
		_radius_lbl.text = "RING SUMO: %.1fm — JANGAN SAMPAI KELUAR GARIS!" % ring_radius

func _trigger_victory(winner_team: int) -> void:
	if _ended:
		return
	_ended = true
	var player_won: bool = (winner_team == 0)
	var widx: int = int(main_node.team_color_idx[winner_team]) if main_node != null else winner_team
	var wname: String = TeamColors.color_name(widx).to_upper()
	var title: String = "JUARA SUMO KNOCKBACK!" if player_won else "TIM %s JUARA SUMO!" % wname
	if player_won and main_node != null:
		VictoryShowcase.launch(main_node, TeamColors.palette(int(main_node.team_color_idx[0]))["main"], Color(0.20, 0.94, 1.0), 4)
	if main_node != null and "stats" in main_node:
		main_node.stats.mode_result(1 if player_won else 0, {"elapsed_sec": int(_elapsed)})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
