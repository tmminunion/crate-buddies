extends VBoxContainer
# Lobi futuristik KUASAI BENTENG / FORTRESS SIEGE (3 War Banners · 4v4v4v4).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ACCENT: Color = Color(1.0, 0.78, 0.2)   # sama dengan accent di ModeRegistry
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _duration_sec: int = 180
var _team_title: Label = null
var _squad_stage: SubWidgets.SquadStage = null
var _map_carousel: SubWidgets.MapCarousel = null
var _dur_btns: Dictionary = {}
var _diff_btns: Dictionary = {}

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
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

	var back := LobbyKit.plate("◀ BACK", Color(0.16, 0.46, 0.80))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)
	head.add_child(LobbyKit.profile_hud())

	head.add_child(UiTheme.make_mode_logo("fortress", "FORTRESS SIEGE · 3 BANNERS", 28))

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pills)
	pills.add_child(UiTheme.pill("OFFLINE · AI", UiTheme.COL_GREEN, Color(1, 1, 1)))
	pills.add_child(UiTheme.pill("3 BENTENG", Color(0.86, 0.56, 0.14), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	var left := LobbyKit.hud_panel("SQUAD KAMU · 4 PEMAIN", ACCENT, [LobbyKit.pill("KUASAI 3 BENTENG", Color(0.86, 0.56, 0.14), Color(1, 1, 1))])
	left.size_flags_stretch_ratio = 1.05
	body.add_child(left)
	_team_title = left.title_label
	var lcol: VBoxContainer = left.body

	_squad_stage = SubWidgets.SquadStage.new()
	_squad_stage.color_selected.connect(func(idx: int):
		_state["pc"] = idx
		_state["ec"] = TeamColors.enemy_for(idx)
		state_changed.emit(_state.duplicate())
	)
	lcol.add_child(_squad_stage)

	var right := LobbyKit.hud_panel("PILIH ARENA PERTEMPURAN", ACCENT)
	right.size_flags_stretch_ratio = 1.0
	body.add_child(right)
	var rcol: VBoxContainer = right.body

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids())
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	var dbar := HBoxContainer.new()
	dbar.alignment = BoxContainer.ALIGNMENT_CENTER
	dbar.add_theme_constant_override("separation", 10)
	rcol.add_child(dbar)
	dbar.add_child(UiTheme.label("DURASI :", 14, UiTheme.COL_GOLD, 5))
	var dseg := PanelContainer.new()
	dseg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dseg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.05, 0.10, 0.22), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	dbar.add_child(dseg)
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	dseg.add_child(drow)
	for pair in [[180, "3 Menit"], [240, "4 Menit"]]:
		var b := Button.new()
		b.text = String(pair[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(90, 38)
		b.add_theme_font_size_override("font_size", 15)
		var sec_cap: int = int(pair[0])
		b.pressed.connect(func():
			_duration_sec = sec_cap
			_refresh_dur_btns()
		)
		drow.add_child(b)
		_dur_btns[sec_cap] = b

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

	var start := LobbyKit.cta("🏰 START FORTRESS »", UiTheme.COL_GOLD, 74.0, 26)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("fortress", {"duration_sec": _duration_sec}))
	rcol.add_child(start)
	_refresh_dur_btns()

func _refresh_dur_btns() -> void:
	for sec in _dur_btns.keys():
		UiTheme.style_segment(_dur_btns[sec], int(sec) == _duration_sec, UiTheme.COL_GOLD)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", Color(pp["glow"]).lightened(0.6))
	if _squad_stage != null:
		_squad_stage.set_team_color(pc)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for key in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[key], key == String(_state["diff"]), UiTheme.COL_GOLD)
