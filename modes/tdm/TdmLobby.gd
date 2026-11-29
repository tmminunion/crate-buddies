extends VBoxContainer
# Lobi terisolasi untuk mode TEAM DEATHMATCH (4v4v4v4 — 4 Markas).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _slots: Array = [
	{"name": "KAMU", "status": "Pemain · Soldier", "is_ai": false},
	{"name": "REKAN 1", "status": "AI · Medic", "is_ai": true},
	{"name": "REKAN 2", "status": "AI · Engineer", "is_ai": true},
	{"name": "REKAN 3", "status": "AI · Soldier", "is_ai": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _slot_avatars: Array = []
var _team_title: Label = null
var _swatches: Dictionary = {}
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var back := UiTheme.btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(142, 48))
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)
	var title := UiTheme.label("TEAM DEATHMATCH · 4v4v4v4", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("OFFLINE · AI", UiTheme.COL_GREEN, Color(1, 1, 1)))
	head.add_child(UiTheme.pill("ONLINE · SEGERA", Color(0.18, 0.22, 0.32), UiTheme.COL_MUTED))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# Kiri: 4 Slot Skuad User + Pemilih Warna Tim Besar (Full Height)
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.08
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(left)
	left.add_child(_build_squad_col())

	# Kanan: 2x2 Grid Foto Arena Estetik + Level AI + Tombol Mulai (Full Height)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 12)
	right.add_child(rcol)

	var arena_hdr := HBoxContainer.new()
	arena_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	arena_hdr.add_theme_constant_override("separation", 10)
	rcol.add_child(arena_hdr)
	arena_hdr.add_child(UiTheme.label("PILIH ARENA PERTEMPURAN", 18, UiTheme.COL_GOLD, 6))

	var map_grid := GridContainer.new()
	map_grid.columns = 2
	map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_grid.add_theme_constant_override("h_separation", 12)
	map_grid.add_theme_constant_override("v_separation", 12)
	rcol.add_child(map_grid)
	for key in MapLoader.list_ids():
		var card := UiTheme.make_map_card(key, func(k: String):
			_state["map"] = k
			state_changed.emit(_state.duplicate())
		, 118.0, true)
		map_grid.add_child(card)
		_map_cards[key] = card

	# Baris Level AI + Tombol Mulai
	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 12)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("LEVEL AI:", 16, UiTheme.COL_GOLD, 5))

	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 22, UiTheme.COL_OUTLINE, 3, 5, 5))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 46)
		b.add_theme_font_size_override("font_size", 18)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var start := UiTheme.btn("MULAI PERTANDINGAN ▶", UiTheme.COL_GREEN, 24, Vector2(0, 70))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("tdm", {}))
	rcol.add_child(start)

func _build_squad_col() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)

	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	col.add_child(top_bar)

	_team_title = UiTheme.label("SKUAD KAMU · 4 PEMAIN", 20, UiTheme.COL_TEXT, 6)
	top_bar.add_child(_team_title)
	top_bar.add_child(UiTheme.pill("VS 3 TIM AI (4v4v4v4)", UiTheme.COL_ORANGE, Color(1, 1, 1)))

	var slots_row := HBoxContainer.new()
	slots_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots_row.add_theme_constant_override("separation", 10)
	col.add_child(slots_row)
	for s in _slots:
		slots_row.add_child(_make_slot_card(s))

	# Panel Pemilih Warna Tim yang Besar & Jelas
	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.13, 0.24, 0.92), 20, UiTheme.COL_OUTLINE, 3, 5, 12))
	col.add_child(color_box)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA TIM KAMU", 15, UiTheme.COL_GOLD, 5))

	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 12)
	cv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size = Vector2(0, 68)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_swatches[i] = sw

	col.add_child(UiTheme.label("3 tim AI lawan otomatis memakai 3 warna lainnya · Respawn jeda 10 dtk/unit", 12, UiTheme.COL_MUTED))
	return col

func _make_slot_card(s: Dictionary) -> Control:
	var is_me: bool = not bool(s["is_ai"])
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD, 18, UiTheme.COL_GOLD if is_me else UiTheme.COL_OUTLINE, 4 if is_me else 3, 7, 8))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var av := UiTheme.BuddyPortrait.new(112, 148, is_me, false)
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	av.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(av)
	v.add_child(UiTheme.label(String(s["name"]), 16, UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT, 5))
	var st := UiTheme.label(String(s["status"]), 12, UiTheme.COL_MUTED)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(0, 28)
	v.add_child(st)
	_slot_avatars.append(av)
	return card

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	for av in _slot_avatars:
		av.set_team_color_idx(pc)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", pp["glow"])
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc, nm)
	for k in _map_cards.keys():
		var card: PanelContainer = _map_cards[k]
		var on: bool = k == String(_state["map"])
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, UiTheme.COL_GOLD if on else UiTheme.COL_OUTLINE, 5 if on else 3, 8 if on else 5, 5))
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])
