extends VBoxContainer
# KillLobby.gd — Sub-lobi premium untuk mode KILL MODE (4v4v4v4 · Adu Eliminasi)
# Mengikuti standar visual BombLobby/FlagsLobby: BuddyPortrait 2x2, swatch warna, kartu map penuh, dan segmented bar.

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _slots: Array = [
	{"name": "KAMU", "status": "Pemain · Pemburu", "is_ai": false},
	{"name": "REKAN 1", "status": "AI · Perakit Senjata", "is_ai": true},
	{"name": "REKAN 2", "status": "AI · Flanker Streak", "is_ai": true},
	{"name": "REKAN 3", "status": "AI · Penyerbu Hotspot", "is_ai": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _target_kills: int = 25
var _slot_avatars: Array = []
var _team_title: Label = null
var _swatches: Dictionary = {}
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}
var _tgt_btns: Dictionary = {}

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
	var title := UiTheme.label("KILL MODE · ADU ELIMINASI", 28, Color(1.0, 0.34, 0.52), 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("RESPAWN 3 DTK", Color(0.82, 0.16, 0.36), Color(1, 1, 1)))
	head.add_child(UiTheme.pill("2× HOTSPOT", Color(0.88, 0.62, 0.10), Color(0.10, 0.06, 0.02)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.06
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(1.0, 0.30, 0.48), 4, 8, 16))
	body.add_child(left)
	left.add_child(_build_squad_col())

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.18
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(right)
	right.add_child(_build_config_col())

func _build_config_col() -> Control:
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 10)
	rcol.add_theme_constant_override("separation", 10)
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL

	rcol.add_child(UiTheme.label("PILIH ARENA KILL MODE", 18, UiTheme.COL_GOLD, 6))

	var mgrid := GridContainer.new()
	mgrid.columns = 2
	mgrid.add_theme_constant_override("h_separation", 10)
	mgrid.add_theme_constant_override("v_separation", 10)
	mgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mgrid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_child(mgrid)
	for key in MapLoader.list_ids():
		var card := UiTheme.make_map_card(key, func(k: String):
			_state["map"] = k
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		, 84.0, true)
		_map_cards[key] = card
		mgrid.add_child(card)

	# Baris Target Eliminasi
	var tbar := HBoxContainer.new()
	tbar.alignment = BoxContainer.ALIGNMENT_CENTER
	tbar.add_theme_constant_override("separation", 10)
	rcol.add_child(tbar)
	tbar.add_child(UiTheme.label("TARGET KILL:", 14, Color(1.0, 0.46, 0.62), 5))
	var tseg := PanelContainer.new()
	tseg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tseg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 20, UiTheme.COL_OUTLINE, 3, 4, 4))
	tbar.add_child(tseg)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	tseg.add_child(trow)
	for cnt in [25, 40, 60]:
		var b := Button.new()
		b.text = "%d Kill" % cnt
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(84, 40)
		b.add_theme_font_size_override("font_size", 15)
		var c_cap: int = cnt
		b.pressed.connect(func():
			_target_kills = c_cap
			_refresh_tgt_btns()
		)
		trow.add_child(b)
		_tgt_btns[cnt] = b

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
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	seg.add_child(drow)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(84, 40)
		b.add_theme_font_size_override("font_size", 15)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		drow.add_child(b)
		_diff_btns[key] = b

	var start := UiTheme.btn("MULAI KILL MODE ▶", Color(0.88, 0.16, 0.36), 30, Vector2(0, 88))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func():
		start_mode_requested.emit("kill", {"target_kills": _target_kills})
	)
	rcol.add_child(start)
	return rcol

func _refresh_tgt_btns() -> void:
	for cnt in _tgt_btns.keys():
		UiTheme.style_segment(_tgt_btns[cnt], int(cnt) == _target_kills, Color(1.0, 0.30, 0.48))

func _build_squad_col() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	col.add_child(top_bar)
	_team_title = UiTheme.label("SKUAD ELIMINASI · 4 PEMAIN", 19, UiTheme.COL_TEXT, 6)
	_team_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_team_title)
	top_bar.add_child(UiTheme.pill("SHUTDOWN +2", Color(0.86, 0.24, 0.42), Color(1, 1, 1)))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	_slot_avatars.clear()
	for s in _slots:
		grid.add_child(_make_slot_card(s))

	var color_box := PanelContainer.new()
	color_box.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.13, 0.24, 0.92), 20, UiTheme.COL_OUTLINE, 3, 5, 10))
	col.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA TIM KAMU", 15, UiTheme.COL_GOLD, 5))
	var sw := HBoxContainer.new()
	sw.add_theme_constant_override("separation", 8)
	cv.add_child(sw)
	for i in range(TeamColors.NAMES.size()):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_size_override("font_size", 14)
		var idx_cap: int = i
		b.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		sw.add_child(b)
		_swatches[i] = b

	col.add_child(UiTheme.label("Langsung bersenjata + isi peluru tiap kill! Killstreak 3/5/8 nyalakan aura; Zona Emas 2× Hotspot gandakan poin!", 12, UiTheme.COL_MUTED))
	return col

func _make_slot_card(s: Dictionary) -> PanelContainer:
	var is_me: bool = not bool(s["is_ai"])
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD, 18, UiTheme.COL_GOLD if is_me else UiTheme.COL_OUTLINE, 4 if is_me else 3, 7, 8))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var av := UiTheme.BuddyPortrait.new(108, 140, is_me, false)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	_slot_avatars.append(av)
	v.add_child(UiTheme.label(String(s["name"]), 16, UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT, 5))
	var st := UiTheme.label(String(s["status"]), 12, UiTheme.COL_MUTED)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	return card

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = int(_state.get("pc", 0))
	var pp: Dictionary = TeamColors.palette(pc)
	if _team_title != null:
		_team_title.text = "TIM %s · KILL MODE" % TeamColors.color_name(pc).to_upper()
	for av in _slot_avatars:
		av.set_team_color_idx(pc)
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc, nm)
	var cur_map: String = String(_state.get("map", MapLoader.DEFAULT_ID))
	for k in _map_cards.keys():
		var on: bool = (String(k) == cur_map)
		var card: PanelContainer = _map_cards[k]
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, Color(1.0, 0.34, 0.52) if on else UiTheme.COL_OUTLINE, 5 if on else 3, 8 if on else 5, 5))
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], String(k) == String(_state.get("diff", "normal")), UiTheme.DIFFS[k]["col"])
	_refresh_tgt_btns()
