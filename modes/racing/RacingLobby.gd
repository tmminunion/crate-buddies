extends VBoxContainer
# Lobi terisolasi untuk mode CUP RACING (CTR Arcade · 6 Pembalap).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _race_laps: int = 3
var _race_avatar: UiTheme.BuddyPortrait
var _race_swatches: Dictionary = {}
var _race_map_cards: Dictionary = {}
var _race_lap_btns: Dictionary = {}
var _race_diff_btns: Dictionary = {}

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var back := UiTheme.btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(138, 48))
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)
	var title := UiTheme.label("CUP RACING · CTR ARCADE", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("6 PEMBALAP", UiTheme.COL_ORANGE, Color(1, 1, 1)))
	head.add_child(UiTheme.pill("DRIFT + ITEM", UiTheme.COL_CYAN, UiTheme.COL_OUTLINE))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	add_child(body)

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(UiTheme.label("PEMBALAP & KART KAMU", 17, UiTheme.COL_GOLD, 5))

	_race_avatar = UiTheme.BuddyPortrait.new(170, 190, true, false)
	_race_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(_race_avatar)

	var color_bar := HBoxContainer.new()
	color_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	color_bar.add_theme_constant_override("separation", 10)
	lv.add_child(color_bar)
	color_bar.add_child(UiTheme.label("WARNA KART:", 13, UiTheme.COL_MUTED, 4))
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(44, 44)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_race_swatches[i] = sw

	var lap_bar := HBoxContainer.new()
	lap_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	lap_bar.add_theme_constant_override("separation", 8)
	lv.add_child(lap_bar)
	lap_bar.add_child(UiTheme.label("JUMLAH LAP:", 13, UiTheme.COL_MUTED, 4))
	for lp in [2, 3, 5]:
		var lb := Button.new()
		lb.text = "%d Lap" % lp
		lb.focus_mode = Control.FOCUS_NONE
		lb.custom_minimum_size = Vector2(82, 38)
		lb.add_theme_font_size_override("font_size", 15)
		var lp_cap: int = lp
		lb.pressed.connect(func():
			_race_laps = lp_cap
			sync_state(_state)
		)
		lap_bar.add_child(lb)
		_race_lap_btns[lp] = lb

	lv.add_child(UiTheme.label("Tahan tombol DRIFT saat belok untuk Mini-Turbo 3 tahap!", 12, UiTheme.COL_MUTED))

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	right.add_child(UiTheme.label("PILIH SIRKUIT", 15, UiTheme.COL_GOLD, 5))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	right.add_child(map_row)
	for key in MapLoader.list_ids():
		var card := UiTheme.make_map_card(key, func(k: String):
			_state["map"] = k
			state_changed.emit(_state.duplicate())
		)
		map_row.add_child(card)
		_race_map_cards[key] = card

	right.add_child(UiTheme.label("LEVEL AI PEMBALAP", 15, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 24, UiTheme.COL_OUTLINE, 3, 5, 5))
	right.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(114, 44)
		b.add_theme_font_size_override("font_size", 17)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_race_diff_btns[key] = b

	var info_box := UiTheme.label("Item Box (?): Turbo Boost ⚡ · Misil Pelacak 🚀 · Perisai 🛡 · Bom 💣", 13, UiTheme.COL_TEXT, 4)
	info_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(info_box)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := UiTheme.btn("MULAI BALAPAN ▶", UiTheme.COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func(): start_mode_requested.emit("racing", {"laps": _race_laps}))
	right.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _race_avatar == null:
		return
	var pc: int = int(_state["pc"])
	_race_avatar.set_team_color_idx(pc)
	for i in _race_swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		UiTheme.style_swatch(_race_swatches[i], pal["main"], int(i) == pc)
	for k in _race_map_cards.keys():
		var card: PanelContainer = _race_map_cards[k]
		var on: bool = k == String(_state["map"])
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, UiTheme.COL_GOLD if on else UiTheme.COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for lp in _race_lap_btns.keys():
		UiTheme.style_segment(_race_lap_btns[lp], int(lp) == _race_laps, UiTheme.COL_ORANGE)
	for k in _race_diff_btns.keys():
		UiTheme.style_segment(_race_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])
