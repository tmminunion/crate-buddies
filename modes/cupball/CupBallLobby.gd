extends VBoxContainer
# Lobi terisolasi untuk mode CUP BALL 3v3 (Sepak Bola Arcade + Turnamen 3 Babak).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _format: String = "cup"       # "quick" (1 match) | "cup" (Turnamen 3 Babak)
var _avatar: UiTheme.BuddyPortrait
var _trophy_lbl: Label
var _swatches: Dictionary = {}
var _map_cards: Dictionary = {}
var _fmt_btns: Dictionary = {}
var _diff_btns: Dictionary = {}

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
	var title := UiTheme.label("CUP BALL 3v3 · TURNAMEN", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("3 vs 3 ARCADE", UiTheme.COL_GREEN, Color(1, 1, 1)))
	head.add_child(UiTheme.pill("2 MENIT", UiTheme.COL_CYAN, UiTheme.COL_OUTLINE))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	add_child(body)

	# Kiri: Profil Piala + Karakter + Warna Tim + Format
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)

	_trophy_lbl = UiTheme.label("🏆 PIALA TURNAMEN: 0", 18, UiTheme.COL_GOLD, 5)
	lv.add_child(_trophy_lbl)

	_avatar = UiTheme.BuddyPortrait.new(172, 186, true, false)
	_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(_avatar)

	var color_bar := HBoxContainer.new()
	color_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	color_bar.add_theme_constant_override("separation", 10)
	lv.add_child(color_bar)
	color_bar.add_child(UiTheme.label("WARNA TIM:", 13, UiTheme.COL_MUTED, 4))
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
		_swatches[i] = sw

	var fmt_bar := HBoxContainer.new()
	fmt_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	fmt_bar.add_theme_constant_override("separation", 8)
	lv.add_child(fmt_bar)
	for entry in [["cup", "Turnamen 3 Babak"], ["quick", "Quick Match"]]:
		var fb := Button.new()
		fb.text = String(entry[1])
		fb.focus_mode = Control.FOCUS_NONE
		fb.custom_minimum_size = Vector2(170, 40)
		fb.add_theme_font_size_override("font_size", 15)
		var f_cap: String = String(entry[0])
		fb.pressed.connect(func():
			_format = f_cap
			sync_state(_state)
		)
		fmt_bar.add_child(fb)
		_fmt_btns[f_cap] = fb

	lv.add_child(UiTheme.label("Dorong & tendang Bola Energi ke gawang kanan! Menang 3 babak untuk Piala Emas.", 12, UiTheme.COL_MUTED))

	# Kanan: Pilih Stadion + Level AI + Mulai
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	right.add_child(UiTheme.label("PILIH STADION", 15, UiTheme.COL_GOLD, 5))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	right.add_child(map_row)
	for key in MapLoader.list_ids():
		var card := UiTheme.make_map_card(key, func(k: String):
			_state["map"] = k
			state_changed.emit(_state.duplicate())
		)
		map_row.add_child(card)
		_map_cards[key] = card

	right.add_child(UiTheme.label("LEVEL AI LAWAN", 15, UiTheme.COL_GOLD, 5))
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
		_diff_btns[key] = b

	var tip := UiTheme.label("Kontrol: Joystick gerak · TENDANG untuk menembak bola keras · DASH untuk mengejar & menghadang!", 13, UiTheme.COL_TEXT, 4)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(tip)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := UiTheme.btn("MULAI CUP BALL ▶", UiTheme.COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func(): start_mode_requested.emit("cupball", {"format": _format, "round": 1}))
	right.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _avatar == null:
		return
	var pc: int = int(_state["pc"])
	_avatar.set_team_color_idx(pc)
	var prog: Dictionary = SurvivalLobby.load_progress()
	_trophy_lbl.text = "🏆 PIALA TURNAMEN: %d" % int(prog.get("cup_trophies", 0))
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc)
	for k in _map_cards.keys():
		var card: PanelContainer = _map_cards[k]
		var on: bool = k == String(_state["map"])
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, UiTheme.COL_GOLD if on else UiTheme.COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for f_k in _fmt_btns.keys():
		UiTheme.style_segment(_fmt_btns[f_k], String(f_k) == _format, UiTheme.COL_ORANGE)
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])
