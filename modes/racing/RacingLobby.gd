extends VBoxContainer
# Lobi terisolasi untuk mode CUP RACING (CTR Arcade · 6 Pembalap · Full-Screen).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
const RaceTrackScript = preload("res://modes/racing/RaceTrack.gd")

var _race_laps: int = 3
var _race_track: String = ""        # "" = trek klasik peta; selain itu id variasi trek (mis. hill_loop)
const KartRacerScript = preload("res://modes/racing/KartRacer.gd")
var _race_class: String = "speedster"
var _cls_btns: Dictionary = {}
var _cls_info: Label = null
var _trk_row: HBoxContainer
var _trk_btns: Dictionary = {}
var _trk_map_built: String = ""
var _race_avatar: UiTheme.BuddyPortrait
var _race_swatches: Dictionary = {}
var _race_map_cards: Dictionary = {}
var _race_lap_btns: Dictionary = {}
var _race_diff_btns: Dictionary = {}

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
	var title := UiTheme.label("CUP RACING · CTR ARCADE", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("6 PEMBALAP", UiTheme.COL_ORANGE, Color(1, 1, 1)))
	head.add_child(UiTheme.pill("DRIFT + ITEM", UiTheme.COL_CYAN, UiTheme.COL_OUTLINE))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# Kiri: Profil Pembalap + Warna Kart Besar + Jumlah Lap (Full Height)
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.95
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 12)
	left.add_child(lv)
	lv.add_child(UiTheme.label("PEMBALAP & KART KAMU", 19, UiTheme.COL_GOLD, 6))

	_race_avatar = UiTheme.BuddyPortrait.new(170, 190, true, false)
	_race_avatar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_race_avatar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(_race_avatar)

	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.13, 0.24, 0.92), 18, UiTheme.COL_OUTLINE, 3, 5, 10))
	lv.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA KART", 14, UiTheme.COL_GOLD, 5))
	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 10)
	cv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size = Vector2(0, 60)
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
	lap_bar.add_theme_constant_override("separation", 10)
	lv.add_child(lap_bar)
	lap_bar.add_child(UiTheme.label("JUMLAH LAP:", 15, UiTheme.COL_GOLD, 4))
	for lp in [2, 3, 5]:
		var lb := Button.new()
		lb.text = "%d Lap" % lp
		lb.focus_mode = Control.FOCUS_NONE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.custom_minimum_size = Vector2(88, 44)
		lb.add_theme_font_size_override("font_size", 16)
		var lp_cap: int = lp
		lb.pressed.connect(func():
			_race_laps = lp_cap
			sync_state(_state)
		)
		lap_bar.add_child(lb)
		_race_lap_btns[lp] = lb

	lv.add_child(UiTheme.label("Gunakan Pad Kiri untuk belok halus + tahan DRIFT untuk Mini-Turbo 3 tahap!", 12, UiTheme.COL_MUTED))

	# Kanan: 2x2 Grid Foto Sirkuit Estetik + Level AI + Mulai (Full Height)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.05
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 12)
	right.add_child(rcol)

	rcol.add_child(UiTheme.label("PILIH SIRKUIT BALAP", 18, UiTheme.COL_GOLD, 6))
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
		_race_map_cards[key] = card

	var trk_bar := HBoxContainer.new()
	trk_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	trk_bar.add_theme_constant_override("separation", 12)
	rcol.add_child(trk_bar)
	trk_bar.add_child(UiTheme.label("TREK:", 16, UiTheme.COL_GOLD, 5))
	_trk_row = HBoxContainer.new()
	_trk_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trk_row.add_theme_constant_override("separation", 6)
	trk_bar.add_child(_trk_row)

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
		_race_diff_btns[key] = b

	# S10: pilih kelas mobil
	rcol.add_child(UiTheme.label("KELAS MOBIL:", 16, UiTheme.COL_GOLD, 5))
	var cls_grid := GridContainer.new()
	cls_grid.columns = 3
	cls_grid.add_theme_constant_override("h_separation", 6)
	cls_grid.add_theme_constant_override("v_separation", 6)
	cls_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.add_child(cls_grid)
	_cls_btns.clear()
	for cid in KartRacerScript.CLASS_ORDER:
		var cb := Button.new()
		cb.text = String(KartRacerScript.CLASSES[cid]["name"])
		cb.focus_mode = Control.FOCUS_NONE
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(110, 40)
		cb.add_theme_font_size_override("font_size", 15)
		var cid_cap: String = String(cid)
		cb.pressed.connect(func():
			_race_class = cid_cap
			sync_state(_state)
		)
		cls_grid.add_child(cb)
		_cls_btns[cid_cap] = cb
	_cls_info = UiTheme.label("", 14, Color(0.80, 0.92, 1.0), 4)
	_cls_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rcol.add_child(_cls_info)

	var start := UiTheme.btn("MULAI BALAPAN ▶", UiTheme.COL_GREEN, 32, Vector2(0, 96))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("racing", {"laps": _race_laps, "track": _race_track, "kart_class": _race_class}))
	rcol.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _race_avatar == null:
		return
	var pc: int = int(_state["pc"])
	_race_avatar.set_team_color_idx(pc)
	for i in _race_swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_race_swatches[i], pal["main"], int(i) == pc, nm)
	for k in _race_map_cards.keys():
		var card: PanelContainer = _race_map_cards[k]
		var on: bool = k == String(_state["map"])
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, UiTheme.COL_GOLD if on else UiTheme.COL_OUTLINE, 5 if on else 3, 8 if on else 5, 5))
	if String(_state["map"]) != _trk_map_built:
		_trk_map_built = String(_state["map"])
		_rebuild_track_row()
	for tk in _trk_btns.keys():
		UiTheme.style_segment(_trk_btns[tk], String(tk) == _race_track, UiTheme.COL_GREEN)
	for ck in _cls_btns.keys():
		UiTheme.style_segment(_cls_btns[ck], String(ck) == _race_class, UiTheme.COL_ORANGE)
	if _cls_info != null:
		var cdef: Dictionary = KartRacerScript.CLASSES[_race_class]
		var bars: Array = cdef["bars"]
		var names: Array = ["KECEPATAN", "AKSELERASI", "KELINCAHAN", "KETAHANAN"]
		var txt: String = String(cdef["desc"])
		for bi in range(4):
			txt += "\n%s  %s%s" % [String(names[bi]).rpad(11), "▮".repeat(int(bars[bi])), "▯".repeat(5 - int(bars[bi]))]
		_cls_info.text = txt
	for lp in _race_lap_btns.keys():
		UiTheme.style_segment(_race_lap_btns[lp], int(lp) == _race_laps, UiTheme.COL_ORANGE)
	for k in _race_diff_btns.keys():
		UiTheme.style_segment(_race_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])

# tombol pilihan trek untuk peta terpilih: KLASIK + variasi trek 3D (jembatan/terowongan/bukit) yang tersedia
func _rebuild_track_row() -> void:
	if _trk_row == null:
		return
	var map_key: String = String(_state["map"])
	var opts: Array = [{"id": "", "name": "KLASIK"}]
	for v in RaceTrackScript.list_variants(map_key):
		opts.append(v)
	var valid: bool = false
	for o in opts:
		if String(o["id"]) == _race_track:
			valid = true
	if not valid:
		_race_track = ""
	for c in _trk_row.get_children():
		_trk_row.remove_child(c)
		c.queue_free()
	_trk_btns.clear()
	for o in opts:
		var b := Button.new()
		b.text = String(o["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(110, 46)
		b.add_theme_font_size_override("font_size", 16)
		var id_cap: String = String(o["id"])
		b.pressed.connect(func():
			_race_track = id_cap
			sync_state(_state)
		)
		_trk_row.add_child(b)
		_trk_btns[id_cap] = b

