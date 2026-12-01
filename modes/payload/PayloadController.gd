extends Node3D
# PayloadController.gd — Kontroler modular untuk PAYLOAD ESCORT (Kawal Kereta Emas 4 Tim).

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const PayloadAiHelper = preload("res://modes/payload/PayloadAiHelper.gd")

const ESCORT_RADIUS: float = 11.5
const GOAL_RADIUS: float = 11.5
const BASE_SPEED: float = 4.6
const MATCH_DURATION_SEC: float = 180.0

var main_node: Node = null
var cart_pos: Vector3 = Vector3.ZERO
var match_timer: float = MATCH_DURATION_SEC
var _ended: bool = false
var _pusher_team: int = -1
var _contested: bool = false
var _pulse_t: float = 0.0
var _start_dists: Array = [40.0, 40.0, 40.0, 40.0]

var _cart_node: Node3D = null
var _ring_mesh: MeshInstance3D = null
var _beacon_mesh: MeshInstance3D = null

var _hud_layer: CanvasLayer = null
var _status_lbl: Label = null
var _timer_lbl: Label = null
var _pct_labels: Array = []

func setup(main_ref: Node, _options: Dictionary) -> void:
	main_node = main_ref
	match_timer = MATCH_DURATION_SEC
	_ended = false
	_pusher_team = -1
	_contested = false

	var gy: float = main_node.get_ground_height(0.0, 0.0) if (main_node != null and main_node.has_method("get_ground_height")) else 0.0
	cart_pos = Vector3(0.0, gy, 0.0)
	for t in range(4):
		var b: Vector2 = main_node.base_xz(t) if main_node != null else Vector2(40, 0)
		_start_dists[t] = maxf(10.0, b.length())

	_build_cart_visual()
	_build_hud()
	_update_hud()
	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("🚂 PAYLOAD ESCORT! TARIK KERETA EMAS DI TENGAH KE MARKASMU!")

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return PayloadAiHelper.decide_target(self, unit)

func _build_cart_visual() -> void:
	_cart_node = Node3D.new()
	add_child(_cart_node)
	_cart_node.global_position = cart_pos

	# Badan kereta peti emas
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.8, 1.8, 4.0)
	body.mesh = bm
	body.position = Vector3(0.0, 1.4, 0.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.80, 0.16)
	gmat.metallic = 0.72
	gmat.roughness = 0.24
	gmat.emission_enabled = true
	gmat.emission = Color(0.85, 0.56, 0.06)
	gmat.emission_energy_multiplier = 0.75
	body.material_override = gmat
	_cart_node.add_child(body)

	# 4 Roda hitam
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.12, 0.14, 0.18)
	for sx in [-1.5, 1.5]:
		for sz in [-1.3, 1.3]:
			var w := MeshInstance3D.new()
			var wm := CylinderMesh.new()
			wm.top_radius = 0.55
			wm.bottom_radius = 0.55
			wm.height = 0.35
			w.mesh = wm
			w.rotation_degrees.z = 90.0
			w.position = Vector3(sx, 0.55, sz)
			w.material_override = wmat
			_cart_node.add_child(w)

	# Suar cahaya vertikal
	_beacon_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.55
	cm.height = 11.0
	_beacon_mesh.mesh = cm
	_beacon_mesh.position = Vector3(0.0, 6.2, 0.0)
	_cart_node.add_child(_beacon_mesh)

	# Cincin kawal di tanah
	_ring_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = ESCORT_RADIUS - 0.55
	tm.outer_radius = ESCORT_RADIUS
	tm.rings = 16
	tm.ring_segments = 48
	_ring_mesh.mesh = tm
	_ring_mesh.rotation_degrees.x = 90.0
	_ring_mesh.position = Vector3(0.0, 0.3, 0.0)
	_cart_node.add_child(_ring_mesh)
	_tint_cart(Color(1.0, 0.84, 0.18))

func _tint_cart(col: Color) -> void:
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = col
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 2.4
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mesh.material_override = rmat

	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.32)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mesh.material_override = bmat

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	_pulse_t += delta
	match_timer = maxf(0.0, match_timer - delta)

	var counts: Array = [0, 0, 0, 0]
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		var d2: float = Vector2(u.global_position.x - cart_pos.x, u.global_position.z - cart_pos.z).length()
		if d2 <= ESCORT_RADIUS:
			var t: int = int(u.team)
			if t >= 0 and t < 4:
				counts[t] = int(counts[t]) + 1

	var present: Array = []
	for t in range(4):
		if int(counts[t]) > 0:
			present.append(t)

	if present.size() > 1:
		_contested = true
		_pusher_team = -1
		_tint_cart(Color(1.0, 0.24, 0.24) if sin(_pulse_t * 14.0) > 0.0 else Color(1.0, 0.84, 0.20))
	elif present.size() == 1:
		_contested = false
		var pusher: int = int(present[0])
		if _pusher_team != pusher:
			_pusher_team = pusher
			_tint_cart(TeamColors.palette(int(main_node.team_color_idx[pusher]))["main"])
		var b: Vector2 = main_node.base_xz(pusher)
		var to_b := Vector2(b.x - cart_pos.x, b.y - cart_pos.z)
		var dist: float = to_b.length()
		if dist <= GOAL_RADIUS:
			_trigger_victory(pusher)
			return
		var spd: float = BASE_SPEED + float(maxi(0, int(counts[pusher]) - 1)) * 1.1
		var step: Vector2 = to_b.normalized() * minf(dist, spd * delta)
		cart_pos.x += step.x
		cart_pos.z += step.y
		cart_pos.y = main_node.get_ground_height(cart_pos.x, cart_pos.z) if main_node.has_method("get_ground_height") else 0.0
		_cart_node.global_position = cart_pos
		_cart_node.rotation.y = atan2(step.x, step.y)
	else:
		_contested = false
		if _pusher_team != -1:
			_pusher_team = -1
			_tint_cart(Color(1.0, 0.84, 0.18))

	_update_hud()
	if match_timer <= 0.0:
		_finish_by_closest()

func _team_progress_pct(team_id: int) -> int:
	if main_node == null:
		return 0
	var b: Vector2 = main_node.base_xz(team_id)
	var dist: float = Vector2(b.x - cart_pos.x, b.y - cart_pos.z).length()
	var start_d: float = float(_start_dists[team_id])
	var pct: float = clampf((1.0 - (dist - GOAL_RADIUS) / maxf(1.0, start_d - GOAL_RADIUS)) * 100.0, 0.0, 100.0)
	return int(roundf(pct))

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
	root.offset_bottom = 112
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(root)

	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.08, 0.14, 0.88), 16, UiTheme.COL_GOLD, 3, 4, 8))
	root.add_child(bar)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hb)

	_pct_labels.clear()
	for t in range(4):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var col: Color = TeamColors.palette(cidx)["main"]
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", UiTheme.comic_box(col.darkened(0.45), 10, col, 2, 2, 6))
		var lbl := UiTheme.label("0%", 15, Color(1, 1, 1), 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
		hb.add_child(pill)
		_pct_labels.append(lbl)

	_timer_lbl = UiTheme.label("03:00", 16, UiTheme.COL_GOLD, 5)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_status_lbl = UiTheme.label("", 13, UiTheme.COL_GOLD, 4)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_status_lbl)

func _update_hud() -> void:
	for t in range(mini(4, _pct_labels.size())):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var sn: String = TeamColors.short_name(cidx).to_upper()
		(_pct_labels[t] as Label).text = "🚂%s %d%%" % [sn, _team_progress_pct(t)]
	if _timer_lbl != null:
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]
	if _status_lbl != null:
		if _contested:
			_status_lbl.text = "⚔️ KERETA CONTESTED! USIR MUSUH DARI RING!"
		elif _pusher_team >= 0:
			var nm: String = TeamColors.short_name(int(main_node.team_color_idx[_pusher_team])).to_upper()
			_status_lbl.text = "🚂 TIM %s MENARIK KERETA EMAS KE MARKASNYA!" % nm
		else:
			_status_lbl.text = "🚂 KERETA EMAS BEBAS — DEKATI UNTUK MENARIKNYA!"

func _finish_by_closest() -> void:
	var best_t: int = 0
	var best_p: int = _team_progress_pct(0)
	for t in range(1, 4):
		var p: int = _team_progress_pct(t)
		if p > best_p:
			best_p = p
			best_t = t
	_trigger_victory(best_t)

func _trigger_victory(winner_team: int) -> void:
	if _ended:
		return
	_ended = true
	var player_won: bool = (winner_team == 0)
	var widx: int = int(main_node.team_color_idx[winner_team]) if main_node != null else winner_team
	var wname: String = TeamColors.color_name(widx).to_upper()
	var title: String = "KERETA EMAS TIBA DI MARKASMU!" if player_won else "TIM %s MENANG PAYLOAD!" % wname
	if player_won and main_node != null:
		VictoryShowcase.launch(main_node, TeamColors.palette(int(main_node.team_color_idx[0]))["main"], UiTheme.COL_GOLD, 4)
	if main_node != null and "stats" in main_node:
		main_node.stats.mode_result(int(_team_progress_pct(0) / 25), {"progress_pct": _team_progress_pct(0)})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
