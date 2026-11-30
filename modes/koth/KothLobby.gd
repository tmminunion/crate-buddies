extends VBoxContainer
# Lobi futuristik KING OF THE HILL (Control Zone · 4v4v4v4).

const UiTheme = preload("res://scripts/UiTheme.gd")
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _rotate_sec: int = 35
var _team_title: Label = null
var _squad_stage: SubWidgets.SquadStage = null
var _map_carousel: SubWidgets.MapCarousel = null
var _rot_btns: Dictionary = {}
var _diff_btns: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(head)

	var back := UiTheme.btn("◀ BACK", Color(0.06, 0.18, 0.40), 17, Vector2(132, 48))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)

	head.add_child(UiTheme.make_mode_logo("koth", "KING OF THE HILL · 4v4v4v4", 28))

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pills)
	pills.add_child(UiTheme.pill("OFFLINE · AI", UiTheme.COL_GREEN, Color(1, 1, 1)))
	pills.add_child(UiTheme.pill("CONTROL ZONE", Color(0.56, 0.28, 0.92), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.05
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 22, UiTheme.COL_OUTLINE, 3, 8, 14))
	body.add_child(left)

	var lcol := VBoxContainer.new()
	lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lcol.add_theme_constant_override("separation", 10)
	left.add_child(lcol)

	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 10)
	lcol.add_child(top_bar)
	_team_title = UiTheme.label("SQUAD KAMU · 4 PEMAIN", 19, UiTheme.COL_TEXT, 6)
	top_bar.add_child(_team_title)
	top_bar.add_child(UiTheme.pill("KUASAI ZONA EMAS", Color(0.56, 0.28, 0.92), Color(1, 1, 1)))

	_squad_stage = SubWidgets.SquadStage.new()
	_squad_stage.color_selected.connect(func(idx: int):
		_state["pc"] = idx
		_state["ec"] = TeamColors.enemy_for(idx)
		state_changed.emit(_state.duplicate())
	)
	lcol.add_child(_squad_stage)

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 22, UiTheme.COL_OUTLINE, 3, 8, 14))
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 8)
	right.add_child(rcol)

	var arena_hdr := HBoxContainer.new()
	arena_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	rcol.add_child(arena_hdr)
	arena_hdr.add_child(UiTheme.label("PILIH ARENA PERTEMPURAN", 17, UiTheme.COL_GOLD, 6))

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids())
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	var rbar := HBoxContainer.new()
	rbar.alignment = BoxContainer.ALIGNMENT_CENTER
	rbar.add_theme_constant_override("separation", 10)
	rcol.add_child(rbar)
	rbar.add_child(UiTheme.label("ROTASI ZONA :", 14, Color(0.76, 0.56, 1.0), 5))
	var rseg := PanelContainer.new()
	rseg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rseg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.05, 0.10, 0.22), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	rbar.add_child(rseg)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 6)
	rseg.add_child(rrow)
	for sec in [25, 35, 50]:
		var b := Button.new()
		b.text = "%ds" % sec
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(76, 38)
		b.add_theme_font_size_override("font_size", 15)
		var sec_cap: int = sec
		b.pressed.connect(func():
			_rotate_sec = sec_cap
			_refresh_rot_btns()
		)
		rrow.add_child(b)
		_rot_btns[sec] = b

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("AI LEVEL :", 14, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.05, 0.10, 0.22), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(84, 38)
		b.add_theme_font_size_override("font_size", 16)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var start := UiTheme.btn("👑 START KING OF THE HILL »", Color(0.62, 0.30, 0.96), 25, Vector2(0, 74))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("koth", {"rotate_sec": _rotate_sec}))
	rcol.add_child(start)
	_refresh_rot_btns()

func _refresh_rot_btns() -> void:
	for sec in _rot_btns.keys():
		UiTheme.style_segment(_rot_btns[sec], int(sec) == _rotate_sec, Color(0.64, 0.36, 1.0))

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", pp["glow"])
	if _squad_stage != null:
		_squad_stage.set_team_color(pc)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for key in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[key], key == String(_state["diff"]), UiTheme.COL_GOLD)
