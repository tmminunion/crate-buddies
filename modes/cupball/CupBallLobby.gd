extends VBoxContainer
# Lobi terisolasi untuk mode CUP BALL 5v5 (Futsal Stadion + Turnamen 3 Babak · Full-Screen).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ACCENT: Color = Color(0.16, 0.94, 0.56)   # sama dengan accent di ModeRegistry
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _format: String = "cup"       # "quick" (1 match) | "cup" (Turnamen 3 Babak)
var _stage_frame: PanelContainer = null
var _stage_tex: TextureRect = null
var _stage_badge: Label = null
var _trophy_lbl: Label
var _swatches: Dictionary = {}
var _map_carousel: SubWidgets.MapCarousel = null
var _fmt_btns: Dictionary = {}
var _diff_btns: Dictionary = {}

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var _hdr_right: Array = [LobbyKit.pill("5 vs 5 STADION", UiTheme.COL_GREEN, Color(1, 1, 1)), LobbyKit.pill("2 BABAK · 5 MENIT", UiTheme.COL_CYAN, Color(1, 1, 1))]
	var head := LobbyKit.sub_header("cupball", "CUP BALL · 5v5", 28, _hdr_right, func(): back_requested.emit())
	add_child(head)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# Kiri: Profil Piala + Karakter + Warna Tim Besar + Format (Full Height)
	var left := LobbyKit.hud_panel("TIM FUTSAL 5v5", ACCENT)
	left.size_flags_stretch_ratio = 0.95
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 10)
	left.body.add_child(lv)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	lv.add_child(top_bar)
	_trophy_lbl = LobbyKit.pill("PIALA TURNAMEN: 0", Color(0.74, 0.52, 0.08), Color(1.0, 0.96, 0.78))
	top_bar.add_child(_trophy_lbl)
	var cb_sp := Control.new()
	cb_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(cb_sp)
	_stage_badge = LobbyKit.pill("TIM BIRU · 5v5", Color(0.10, 0.42, 0.86), Color(1, 1, 1))
	top_bar.add_child(_stage_badge)

	_stage_frame = PanelContainer.new()
	_stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_frame.custom_minimum_size = Vector2(0, 210)
	_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, ACCENT, 2, 0.55, 2))
	lv.add_child(_stage_frame)
	var cb_clip := PanelContainer.new()
	cb_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	cb_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cb_csb := StyleBoxFlat.new()
	cb_csb.bg_color = Color(0.04, 0.08, 0.18, 1.0)
	cb_csb.set_corner_radius_all(12)
	cb_clip.add_theme_stylebox_override("panel", cb_csb)
	_stage_frame.add_child(cb_clip)
	_stage_tex = TextureRect.new()
	_stage_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_stage_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cb_clip.add_child(_stage_tex)

	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.025, 0.065, 0.165, 0.70), 18, Color(0.14, 0.84, 1.0, 0.78), 2, 4, 10))
	lv.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA JERSEY", 14, UiTheme.COL_GOLD, 5))
	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 10)
	cv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size = Vector2(0, 72)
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
	fmt_bar.add_theme_constant_override("separation", 10)
	lv.add_child(fmt_bar)
	for entry in [["cup", "Turnamen 3 Babak"], ["quick", "Quick Match"]]:
		var fb := Button.new()
		fb.text = String(entry[1])
		fb.focus_mode = Control.FOCUS_NONE
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(150, 44)
		fb.add_theme_font_size_override("font_size", 16)
		var f_cap: String = String(entry[0])
		fb.pressed.connect(func():
			_format = f_cap
			sync_state(_state)
		)
		fmt_bar.add_child(fb)
		_fmt_btns[f_cap] = fb

	lv.add_child(UiTheme.label("Tendang Bola Energi ke gawang kanan! Menang 3 babak untuk Piala Emas.", 12, UiTheme.COL_MUTED))

	# Kanan: 2x2 Grid Foto Stadion + Level AI + Mulai (Full Height)
	var right := LobbyKit.hud_panel("PILIH STADION FUTSAL", ACCENT)
	right.size_flags_stretch_ratio = 1.05
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 12)
	right.body.add_child(rcol)

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids())
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 12)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("LEVEL AI:", 16, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.03, 0.08, 0.19, 0.72), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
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

	var start := LobbyKit.cta("⚽ START CUP BALL 5v5 »", Color(0.14, 0.84, 0.46), 76.0, 25)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("cupball", {"format": _format, "round": 1}))
	rcol.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _stage_tex == null:
		return
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	var stage_path: String = "res://assets/sub/stage_cupball.jpg" if ResourceLoader.exists("res://assets/sub/stage_cupball.jpg") else ("res://assets/squad/squad_%d.jpg" % clampi(pc, 0, 3))
	if ResourceLoader.exists(stage_path):
		_stage_tex.texture = load(stage_path) as Texture2D
	if _stage_frame != null:
		_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, pp["glow"], 2, 0.55, 2))
	if _stage_badge != null:
		_stage_badge.text = "TIM %s · 5v5" % TeamColors.color_name(pc).to_upper()
		var bsb := LobbyKit.neon_box(Color(pp["main"]).darkened(0.45), 14, pp["glow"], 2, 0.35, 3)
		bsb.content_margin_left = 12; bsb.content_margin_right = 12; bsb.content_margin_top = 4; bsb.content_margin_bottom = 4
		_stage_badge.add_theme_stylebox_override("normal", bsb)
	var prog: Dictionary = SurvivalLobby.load_progress()
	_trophy_lbl.text = "PIALA TURNAMEN: %d" % int(prog.get("cup_trophies", 0))
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc, nm)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for f_k in _fmt_btns.keys():
		UiTheme.style_segment(_fmt_btns[f_k], String(f_k) == _format, UiTheme.COL_ORANGE)
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])
