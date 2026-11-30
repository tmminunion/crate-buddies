extends VBoxContainer
# Lobi futuristik TEAM DEATHMATCH (4v4v4v4 — 4 Markas).
# Memakai logo gambar esports (`assets/sub/logo_tdm.png`), panggung 4 skuad berwarna futuristik
# (`SubWidgets.SquadStage`), dan pemilih arena geser (`SubWidgets.MapCarousel`).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _team_title: Label = null
var _squad_stage: SubWidgets.SquadStage = null
var _map_carousel: SubWidgets.MapCarousel = null
var _diff_btns: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	# 1. HEADER: BACK Kiri · Logo Gambar TEAM DEATHMATCH Tengah · Pill Status Kanan
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(head)

	var back := LobbyKit.btn("◀ BACK", Color(0.16, 0.46, 0.80), 17, Vector2(132, 48))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)

	head.add_child(UiTheme.make_mode_logo("tdm", "TEAM DEATHMATCH · 4v4v4v4", 30))

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pills)
	pills.add_child(LobbyKit.pill("OFFLINE · AI", UiTheme.COL_GREEN, Color(1, 1, 1)))
	pills.add_child(LobbyKit.pill("4v4v4v4", Color(0.08, 0.20, 0.44), UiTheme.COL_GOLD))

	# 2. BODY: Kiri Panggung Skuad 4 Pemain + Warna Tim | Kanan Carousel Arena Geser + Level AI + Start
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	# KIRI: SQUAD KAMU - 4 PEMAIN
	var left := LobbyKit.hud_panel("SQUAD KAMU · 4 PEMAIN", LobbyKit.NEON, [LobbyKit.pill("VS 3 TIM AI", UiTheme.COL_ORANGE, Color(1, 1, 1))])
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

	# KANAN: PILIH ARENA PERTEMPURAN (GESER / CAROUSEL) + LEVEL AI + START
	var right := LobbyKit.hud_panel("PILIH ARENA PERTEMPURAN", UiTheme.COL_GOLD)
	body.add_child(right)
	var rcol: VBoxContainer = right.body

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids())
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	# Baris Level AI
	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("AI LEVEL :", 15, UiTheme.COL_GOLD, 5))

	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.05, 0.10, 0.22), 16, Color(0.18, 0.88, 1.0, 0.55), 2, 0.2, 4))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(88, 42)
		b.add_theme_font_size_override("font_size", 17)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var start := LobbyKit.cta("⚔ START PERTANDINGAN »", UiTheme.COL_GOLD, 78, 28)
	start.pressed.connect(func(): start_mode_requested.emit("tdm", {}))
	rcol.add_child(start)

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
		var on: bool = key == String(_state["diff"])
		LobbyKit.style_segment(_diff_btns[key], on, UiTheme.COL_GOLD)
