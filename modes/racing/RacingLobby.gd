extends VBoxContainer
# Lobi terisolasi untuk mode CUP RACING (CTR Arcade · 6 Pembalap · Full-Screen).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
const RaceTrackScript = preload("res://modes/racing/RaceTrack.gd")
const KartRacerScript = preload("res://modes/racing/KartRacer.gd")

var _race_laps: int = 3
var _race_fx: String = "high"
var _fx_toggle: Button = null
var _race_track: String = ""
var _race_class: String = "speedster"
var _cls_btns: Dictionary = {}
var _cls_info: Label = null
var _trk_row: HBoxContainer = null
var _trk_btns: Dictionary = {}
var _trk_map_built: String = ""
var _race_avatar: LobbyKit.KartPortrait = null
var _race_swatches: Dictionary = {}
var _map_carousel: SubWidgets.MapCarousel = null
var _race_lap_btns: Dictionary = {}
var _race_diff_btns: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var _hdr_right: Array = [LobbyKit.pill("6 PEMBALAP", UiTheme.COL_ORANGE, Color(1, 1, 1)), LobbyKit.pill("DRIFT + ITEM", UiTheme.COL_CYAN, Color(1, 1, 1))]
	var head := LobbyKit.sub_header("racing", "CUP RACING · 6 RACERS", 28, _hdr_right, func(): back_requested.emit())
	add_child(head)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	# Kiri: Pembalap & Kart + Warna Kart + Jumlah Lap
	var left := LobbyKit.hud_panel("PEMBALAP & KART", LobbyKit.NEON)
	left.size_flags_stretch_ratio = 0.95
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 8)
	left.body.add_child(lv)

	var av_lbl := UiTheme.label("PEMBALAP & KART KAMU", 17, UiTheme.COL_GOLD, 6)
	LobbyKit.slant(av_lbl)
	lv.add_child(av_lbl)

	if ResourceLoader.exists("res://assets/sub/race_banner.png"):
		var r_frame := PanelContainer.new()
		r_frame.custom_minimum_size = Vector2(0, 114)
		r_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 14, LobbyKit.NEON, 2, 0.45, 2))
		lv.add_child(r_frame)
		var r_clip := PanelContainer.new()
		r_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		r_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var r_csb := StyleBoxFlat.new()
		r_csb.bg_color = Color(0.04, 0.08, 0.18, 1.0)
		r_csb.set_corner_radius_all(12)
		r_clip.add_theme_stylebox_override("panel", r_csb)
		r_frame.add_child(r_clip)
		var r_tex := TextureRect.new()
		r_tex.texture = load("res://assets/sub/race_banner.png") as Texture2D
		r_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r_clip.add_child(r_tex)

	_race_avatar = LobbyKit.KartPortrait.new(136, 128, true)
	_race_avatar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_race_avatar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(_race_avatar)

	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.025, 0.065, 0.165, 0.75), 14, Color(0.14, 0.84, 1.0, 0.78), 2, 0.35, 8))
	lv.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA KART", 13, UiTheme.COL_GOLD, 5))
	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 8)
	cv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size = Vector2(0, 56)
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
	lap_bar.add_child(UiTheme.label("LAP :", 14, UiTheme.COL_GOLD, 4))
	for lp in [2, 3, 5]:
		var lb := Button.new()
		lb.text = "%d Lap" % lp
		lb.focus_mode = Control.FOCUS_NONE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.custom_minimum_size = Vector2(78, 38)
		lb.add_theme_font_size_override("font_size", 15)
		var lp_cap: int = lp
		lb.pressed.connect(func():
			_race_laps = lp_cap
			sync_state(_state)
		)
		lap_bar.add_child(lb)
		_race_lap_btns[lp] = lb

	lv.add_child(UiTheme.label("Pad Kiri belok halus + tahan DRIFT untuk Mini-Turbo 3 tahap!", 12, UiTheme.COL_MUTED))

	# Kanan: Pilih Sirkuit + Trek/Efek + Level AI + Kelas Mobil + Tombol Start (terlihat penuh)
	var right := LobbyKit.hud_panel("PILIH SIRKUIT BALAP", LobbyKit.GOLD)
	right.size_flags_stretch_ratio = 1.05
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 8)
	right.body.add_child(rcol)

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids(), 250.0)
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	var trk_bar := HBoxContainer.new()
	trk_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	trk_bar.add_theme_constant_override("separation", 8)
	rcol.add_child(trk_bar)
	trk_bar.add_child(UiTheme.label("TREK :", 14, UiTheme.COL_GOLD, 4))
	_trk_row = HBoxContainer.new()
	_trk_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trk_row.add_theme_constant_override("separation", 6)
	trk_bar.add_child(_trk_row)
	_fx_toggle = Button.new()
	_fx_toggle.focus_mode = Control.FOCUS_NONE
	_fx_toggle.custom_minimum_size = Vector2(132, 38)
	_fx_toggle.add_theme_font_size_override("font_size", 14)
	_fx_toggle.pressed.connect(func():
		_race_fx = "low" if _race_fx == "high" else "high"
		sync_state(_state)
	)
	trk_bar.add_child(_fx_toggle)

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 8)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("AI LEVEL :", 14, UiTheme.COL_GOLD, 4))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.19, 0.72), 12, Color(LobbyKit.NEON.r, LobbyKit.NEON.g, LobbyKit.NEON.b, 0.45), 2, 0.0, 3))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(84, 36)
		b.add_theme_font_size_override("font_size", 15)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_race_diff_btns[key] = b

	var cls_bar := HBoxContainer.new()
	cls_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	cls_bar.add_theme_constant_override("separation", 8)
	rcol.add_child(cls_bar)
	cls_bar.add_child(UiTheme.label("KELAS :", 14, UiTheme.COL_GOLD, 4))
	var cls_grid := GridContainer.new()
	cls_grid.columns = 3
	cls_grid.add_theme_constant_override("h_separation", 6)
	cls_grid.add_theme_constant_override("v_separation", 4)
	cls_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cls_bar.add_child(cls_grid)
	_cls_btns.clear()
	for cid in KartRacerScript.CLASS_ORDER:
		var cb := Button.new()
		cb.text = String(KartRacerScript.CLASSES[cid]["name"])
		cb.focus_mode = Control.FOCUS_NONE
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(96, 34)
		cb.add_theme_font_size_override("font_size", 14)
		var cid_cap: String = String(cid)
		cb.pressed.connect(func():
			_race_class = cid_cap
			sync_state(_state)
		)
		cls_grid.add_child(cb)
		_cls_btns[cid_cap] = cb

	_cls_info = UiTheme.label("", 12, Color(0.80, 0.92, 1.0), 3)
	_cls_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rcol.add_child(_cls_info)

	var start := LobbyKit.cta("START CUP RACING", LobbyKit.GOLD, 54.0, 22)
	if ResourceLoader.exists("res://assets/ui/btn_race_start.png"):
		var r_sbt := StyleBoxTexture.new()
		var r_tex := load("res://assets/ui/btn_race_start.png") as Texture2D
		r_sbt.texture = r_tex
		r_sbt.content_margin_left = 24.0
		r_sbt.content_margin_right = 24.0
		r_sbt.content_margin_top = 8.0
		r_sbt.content_margin_bottom = 8.0
		var r_hov := r_sbt.duplicate() as StyleBoxTexture
		r_hov.modulate_color = Color(1.15, 1.15, 1.15, 1.0)
		var r_prs := r_sbt.duplicate() as StyleBoxTexture
		r_prs.modulate_color = Color(0.85, 0.85, 0.85, 1.0)
		start.add_theme_stylebox_override("normal", r_sbt)
		start.add_theme_stylebox_override("hover", r_hov)
		start.add_theme_stylebox_override("pressed", r_prs)
	start.custom_minimum_size = Vector2(0, 56)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("racing", {"laps": _race_laps, "track": _race_track, "kart_class": _race_class, "fx": _race_fx}))
	rcol.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _race_avatar == null:
		return
	var pc: int = int(_state["pc"])
	_race_avatar.set_kart_appearance(pc, _race_class)
	for i in _race_swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		LobbyKit.style_swatch(_race_swatches[i], pal["main"], int(i) == pc, nm)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	if String(_state["map"]) != _trk_map_built:
		_trk_map_built = String(_state["map"])
		_rebuild_track_row()
	for tk in _trk_btns.keys():
		LobbyKit.style_segment(_trk_btns[tk], String(tk) == _race_track, UiTheme.COL_GREEN)
	if _fx_toggle != null:
		_fx_toggle.text = "EFEK: TINGGI" if _race_fx == "high" else "EFEK: RENDAH"
		LobbyKit.style_segment(_fx_toggle, _race_fx == "high", UiTheme.COL_CYAN)
	for ck in _cls_btns.keys():
		LobbyKit.style_segment(_cls_btns[ck], String(ck) == _race_class, UiTheme.COL_ORANGE)
	if _cls_info != null:
		var cdef: Dictionary = KartRacerScript.CLASSES[_race_class]
		var bars: Array = cdef["bars"]
		var names: Array = ["KECEPATAN", "AKSELERASI", "KELINCAHAN", "KETAHANAN"]
		var txt: String = "%s · %s  %s%s · %s  %s%s" % [
			String(cdef["desc"]),
			String(names[0]).substr(0, 3), "▮".repeat(int(bars[0])), "▯".repeat(5 - int(bars[0])),
			String(names[1]).substr(0, 3), "▮".repeat(int(bars[1])), "▯".repeat(5 - int(bars[1])),
		]
		_cls_info.text = txt
	for lp in _race_lap_btns.keys():
		LobbyKit.style_segment(_race_lap_btns[lp], int(lp) == _race_laps, UiTheme.COL_ORANGE)
	for k in _race_diff_btns.keys():
		LobbyKit.style_segment(_race_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])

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
		b.custom_minimum_size = Vector2(96, 38)
		b.add_theme_font_size_override("font_size", 14)
		var id_cap: String = String(o["id"])
		b.pressed.connect(func():
			_race_track = id_cap
			sync_state(_state)
		)
		_trk_row.add_child(b)
		_trk_btns[id_cap] = b
