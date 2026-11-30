extends VBoxContainer
# BombLobby.gd — Sub-lobi terisolasi untuk mode BOMB MODE (4v4v4v4 · Pasang & Jinakkan Bom).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _slots: Array = [
	{"name": "KAMU", "status": "Pemain · Penyerang", "is_ai": false},
	{"name": "REKAN 1", "status": "AI · Pengawal Bom", "is_ai": true},
	{"name": "REKAN 2", "status": "AI · Penjinak", "is_ai": true},
	{"name": "REKAN 3", "status": "AI · Penyerbu", "is_ai": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _fuse_sec: int = 10
var _slot_avatars: Array = []
var _team_title: Label = null
var _swatches: Dictionary = {}
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}
var _fuse_btns: Dictionary = {}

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
	var title := UiTheme.label("BOMB MODE · PASANG & JINAKKAN", 28, Color(1.0, 0.44, 0.20), 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("BOM TENGAH", Color(0.86, 0.24, 0.14), Color(1, 1, 1)))
	head.add_child(UiTheme.pill("RESPAWN 30 DTK", Color(0.14, 0.62, 0.88), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# Kiri: Skuad + Warna Tim + Ringkasan Aturan Bom
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.06
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(1.0, 0.38, 0.16), 4, 8, 16))
	body.add_child(left)
	left.add_child(_build_squad_col())

	# Kanan: 2x2 Arena + Timer Bom + Level AI + Mulai
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 10)
	right.add_child(rcol)

	rcol.add_child(UiTheme.label("PILIH ARENA BOMB MODE", 18, UiTheme.COL_GOLD, 6))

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
		, 108.0, true)
		map_grid.add_child(card)
		_map_cards[key] = card

	# Baris Timer Bom (15d / 20d)
	var fuse_bar := HBoxContainer.new()
	fuse_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	fuse_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(fuse_bar)
	fuse_bar.add_child(UiTheme.label("TIMER BOM:", 15, Color(1.0, 0.52, 0.22), 5))
	var fseg := PanelContainer.new()
	fseg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fseg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 20, UiTheme.COL_OUTLINE, 3, 4, 4))
	fuse_bar.add_child(fseg)
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 6)
	fseg.add_child(frow)
	for sec in [10, 15]:
		var b := Button.new()
		b.text = "%d Detik" % sec
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 40)
		b.add_theme_font_size_override("font_size", 16)
		var s_cap: int = sec
		b.pressed.connect(func():
			_fuse_sec = s_cap
			_refresh_fuse_btns()
		)
		frow.add_child(b)
		_fuse_btns[sec] = b

	# Baris Level AI
	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("LEVEL AI:", 15, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 20, UiTheme.COL_OUTLINE, 3, 4, 4))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(90, 42)
		b.add_theme_font_size_override("font_size", 17)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var start := UiTheme.btn("MULAI BOMB MODE ▶", Color(0.92, 0.34, 0.12), 30, Vector2(0, 92))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("bomb", {"fuse": _fuse_sec, "defuse": 3.0}))
	rcol.add_child(start)
	_refresh_fuse_btns()

func _refresh_fuse_btns() -> void:
	for sec in _fuse_btns.keys():
		UiTheme.style_segment(_fuse_btns[sec], int(sec) == _fuse_sec, Color(1.0, 0.42, 0.16))

func _build_squad_col() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)

	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	col.add_child(top_bar)
	_team_title = UiTheme.label("SKUAD PENYERBU · 4 PEMAIN", 20, UiTheme.COL_TEXT, 6)
	top_bar.add_child(_team_title)
	top_bar.add_child(UiTheme.pill("MARKAS KEBAL PELURU", Color(0.76, 0.22, 0.16), Color(1, 1, 1)))

	var slots_row := HBoxContainer.new()
	slots_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots_row.add_theme_constant_override("separation", 10)
	col.add_child(slots_row)
	for s in _slots:
		slots_row.add_child(_make_slot_card(s))

	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.13, 0.24, 0.92), 20, UiTheme.COL_OUTLINE, 3, 5, 10))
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
		sw.custom_minimum_size = Vector2(0, 62)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_swatches[i] = sw

	col.add_child(UiTheme.label("Rebut Bom C4 di tengah peta → Pasang di markas lawan (10 dtk) → Jaga jangan sampai di-Defuse!", 12, UiTheme.COL_MUTED))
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
	var av := UiTheme.BuddyPortrait.new(108, 140, is_me, false)
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	av.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(av)
	v.add_child(UiTheme.label(String(s["name"]), 16, UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT, 5))
	var st := UiTheme.label(String(s["status"]), 12, UiTheme.COL_MUTED)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(0, 26)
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
