extends VBoxContainer
# ZombieLobby.gd — Sub-lobi premium untuk mode ZOMBIE INFECTION (15 Survivor vs 1 Alpha Zombie).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _slots: Array = [
	{"name": "KAMU", "status": "Survivor Utama", "is_ai": false, "zombie": false},
	{"name": "14 REKAN", "status": "Skuad Survivor AI", "is_ai": true, "zombie": false},
	{"name": "ALPHA ZOMBIE", "status": "Cepat · HP Tebal", "is_ai": true, "zombie": true},
	{"name": "INFEKSI", "status": "Korban Jadi Zombie", "is_ai": true, "zombie": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _duration_sec: int = 120
var _slot_avatars: Array = []
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}
var _dur_btns: Dictionary = {}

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
	var title := UiTheme.label("ZOMBIE INFECTION · WABAH CUP", 26, Color(0.36, 1.0, 0.44), 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("15 vs 1 ALPHA", Color(0.14, 0.64, 0.24), Color(1, 1, 1)))
	head.add_child(UiTheme.pill("BERTAHAN HIDUP", Color(0.78, 0.20, 0.26), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.06
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(0.32, 0.96, 0.40), 4, 8, 16))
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
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_child(UiTheme.label("PILIH ARENA KARANTINA", 18, Color(0.45, 1.0, 0.50), 6))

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

	var tbar := HBoxContainer.new()
	tbar.alignment = BoxContainer.ALIGNMENT_CENTER
	tbar.add_theme_constant_override("separation", 10)
	rcol.add_child(tbar)
	tbar.add_child(UiTheme.label("DURASI:", 15, UiTheme.COL_GOLD, 5))
	var tseg := PanelContainer.new()
	tseg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tseg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 20, UiTheme.COL_OUTLINE, 3, 4, 4))
	tbar.add_child(tseg)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	tseg.add_child(trow)
	for pair in [[120, "2 Menit"], [150, "2.5 Menit"]]:
		var b := Button.new()
		b.text = String(pair[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 40)
		b.add_theme_font_size_override("font_size", 15)
		var s_cap: int = int(pair[0])
		b.pressed.connect(func():
			_duration_sec = s_cap
			_refresh_dur_btns()
		)
		trow.add_child(b)
		_dur_btns[s_cap] = b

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

	var start := UiTheme.btn("MULAI ZOMBIE INFECTION ▶", Color(0.14, 0.70, 0.28), 28, Vector2(0, 88))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func():
		start_mode_requested.emit("zombie", {"duration_sec": _duration_sec})
	)
	rcol.add_child(start)
	return rcol

func _refresh_dur_btns() -> void:
	for sec in _dur_btns.keys():
		UiTheme.style_segment(_dur_btns[sec], int(sec) == _duration_sec, Color(0.28, 0.94, 0.40))

func _build_squad_col() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	col.add_child(top_bar)
	var ttl := UiTheme.label("SURVIVOR vs WABAH ZOMBIE", 19, UiTheme.COL_TEXT, 6)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(ttl)
	top_bar.add_child(UiTheme.pill("AMUNISI AUTO-ISI", Color(0.14, 0.56, 0.86), Color(1, 1, 1)))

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

	col.add_child(UiTheme.label("15 Survivor bersenjata melawan 1 Alpha Zombie cepat! Setiap Survivor yang tumbang langsung berubah jadi Zombie.", 13, UiTheme.COL_MUTED))
	return col

func _make_slot_card(s: Dictionary) -> PanelContainer:
	var is_me: bool = not bool(s["is_ai"])
	var is_z: bool = bool(s["zombie"])
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bcol: Color = Color(0.32, 0.98, 0.40) if is_z else (UiTheme.COL_GOLD if is_me else UiTheme.COL_OUTLINE)
	card.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.18, 0.10) if is_z else UiTheme.COL_CARD, 18, bcol, 4 if (is_me or is_z) else 3, 7, 8))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var av := UiTheme.BuddyPortrait.new(108, 140, is_me, is_z)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	_slot_avatars.append({"av": av, "zombie": is_z})
	v.add_child(UiTheme.label(String(s["name"]), 16, Color(0.45, 1.0, 0.50) if is_z else (UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT), 5))
	var st := UiTheme.label(String(s["status"]), 12, UiTheme.COL_MUTED)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	return card

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = int(_state.get("pc", 0))
	var pp: Dictionary = TeamColors.palette(pc)
	for entry in _slot_avatars:
		var av = entry["av"]
		av.set_color(Color(0.22, 0.92, 0.30) if bool(entry["zombie"]) else pp["main"])
	var cur_map: String = String(_state.get("map", MapLoader.DEFAULT_ID))
	for k in _map_cards.keys():
		var on: bool = (String(k) == cur_map)
		(_map_cards[k] as PanelContainer).add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, Color(0.36, 1.0, 0.44) if on else UiTheme.COL_OUTLINE, 5 if on else 3, 8 if on else 5, 5))
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], String(k) == String(_state.get("diff", "normal")), UiTheme.DIFFS[k]["col"])
	_refresh_dur_btns()
