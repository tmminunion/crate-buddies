extends VBoxContainer
# LudoLobby.gd — Lobi utama geser pilih Map Ludo 3D -> Sub-menu pilihan Warna, Tipe Game, & Dadu.
# Selaras dengan gaya visual & komponen LobbyKit / UiTheme milik The Cup Tip.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const LudoCatalog = preload("res://modes/ludo/LudoCatalog.gd")
const LudoMabarScript = preload("res://modes/ludo/LudoMabar.gd")
const LudoNetScript = preload("res://scripts/LudoNet.gd")

const ACCENT: Color = Color(0.24, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.84, 0.20)
const START_TXT: String = "START LUDO 3D »"

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": "sky_island", "diff": "normal", "pc": 0, "ec": 1}
var _view_mode: String = "map_select" # "map_select" (lobi utama geser map) | "sub_menu" (warna, tipe game, dadu)
var _player_count: int = 4     # 2 (1v1 Diagonal) | 4 (4 Pemain)
var _pawns_per_player: int = 4 # 4 (Klasik) | 2 (Cepat)
var _board_id: String = LudoCatalog.DEFAULT_BOARD_ID
var _dice_id: String = LudoCatalog.DEFAULT_DICE_ID
var _flag_id: String = LudoCatalog.DEFAULT_FLAG_ID

var _swatches: Dictionary = {}
var _count_btns: Dictionary = {}
var _format_btns: Dictionary = {}
var _board_ids: Array = []
var _dice_row: HBoxContainer = null
var _dice_btns: Dictionary = {}
var _flag_row: HBoxContainer = null
var _flag_btns: Dictionary = {}
var _diff_btns: Dictionary = {}

# Container 2 tahap (lobi utama geser map <-> sub-menu warna, tipe game, dadu)
var _map_view: Control = null
var _sub_view: Control = null
var _map_select_btn: Button = null
var _sub_back_btn: Button = null
var _map_drag_id: int = -1
var _map_drag_start_x: float = 0.0
var _map_drag_moved: bool = false

# Elemen Lobi Utama Geser Map
var _main_map_frame: LobbyKit.HexMediaFrame = null
var _main_map_tex: TextureRect = null
var _main_map_title: Label = null
var _main_map_sub: Label = null
var _main_map_idx: Label = null
var _main_map_status_pill: Label = null
var _main_dots_box: HBoxContainer = null

# Panggung gambar kiri di sub-menu (berganti sesuai warna pion)
var _team_title: Label = null
var _stage_frame: LobbyKit.HexMediaFrame = null
var _stage_pic: TextureRect = null
var _stage_pill: Label = null
var _stage_pc: int = -1
var _hero_cache: Dictionary = {}

# Badge map aktif di sub-menu
var _board_title_lbl: Label = null
var _board_sub_lbl: Label = null
var _board_idx_lbl: Label = null

var _summary_lbl: Label = null
var _start_btn: Button = null
var _mabar_btn: Button = null          # LM2: tombol MABAR di header
var _mabar_modal: Control = null       # LM2: modal room online (LudoMabar.gd)
var _mabar_peer_colors: Dictionary = {} # peerId -> indeks warna TeamColors (0..3) live di lobi

# Ikon bulat kecil di tombol warna (urutan = TeamColors: 0 Biru, 1 Merah, 2 Kuning, 3 Hijau)
const PAWN_COLOR_ICONS: Dictionary = {
	0: "res://assets/ludo/pawn_blue.jpg",
	1: "res://assets/ludo/pawn_red.jpg",
	2: "res://assets/ludo/pawn_yellow.jpg",
	3: "res://assets/ludo/pawn_green.jpg",
}
# Gambar besar panggung (dari Pictures, 720px) — berganti saat warna dipilih
const HERO_IMAGES: Dictionary = {
	0: "res://assets/ludo/hero_0.jpg",
	1: "res://assets/ludo/hero_1.jpg",
	2: "res://assets/ludo/hero_2.jpg",
	3: "res://assets/ludo/hero_3.jpg",
}

static func _load_pawn_color_icon(team_idx: int) -> Texture2D:
	var path: String = String(PAWN_COLOR_ICONS.get(team_idx, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img != null:
		img = img.duplicate() as Image
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var w: int = img.get_width()
		var h: int = img.get_height()
		var rad_f: float = float(mini(w, h)) * 0.5
		var cx: float = float(w) * 0.5
		var cy: float = float(h) * 0.5
		for y in range(h):
			for x in range(w):
				var dx: float = float(x) + 0.5 - cx
				var dy: float = float(y) + 0.5 - cy
				var dist: float = sqrt(dx * dx + dy * dy)
				if dist >= rad_f:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
				elif dist > rad_f - 1.5:
					var a: float = clampf((rad_f - dist) / 1.5, 0.0, 1.0)
					var c: Color = img.get_pixel(x, y)
					img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
		return ImageTexture.create_from_image(img)
	return tex

func _hero_texture(idx: int) -> Texture2D:
	if _hero_cache.has(idx):
		return _hero_cache[idx] as Texture2D
	var path: String = String(HERO_IMAGES.get(idx, ""))
	var tex: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		tex = _load_pawn_color_icon(idx) # cadangan bila gambar hero belum ada
	_hero_cache[idx] = tex
	return tex

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	MabarNet.status_changed.connect(_on_mabar_changed)
	MabarNet.roster_updated.connect(_on_mabar_roster)
	MabarNet.match_started.connect(_on_mabar_match_started)
	MabarNet.packet_received.connect(_on_mabar_packet)
	_connect_dlc()
	_rebuild_board_list()
	_rebuild_dice_buttons()
	_rebuild_flag_buttons()
	_set_view_mode("map_select")
	sync_state(_state)

func _connect_dlc() -> void:
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_signal("dlc_updated") and not dlc.dlc_updated.is_connected(_on_dlc_updated):
		dlc.dlc_updated.connect(_on_dlc_updated)

func _on_dlc_updated() -> void:
	_rebuild_board_list()
	_rebuild_dice_buttons()
	_rebuild_flag_buttons()
	_refresh_option_buttons()

# ---------------------------------------------------------------- UI (LOBI UTAMA GESER MAP + SUB-MENU)
func _build_ui() -> void:
	var hdr_right: Array = [
		LobbyKit.pill("PAPAN 3D · DLC JSON", UiTheme.COL_CYAN, Color(1, 1, 1)),
		LobbyKit.pill("DADU & STRATEGI", GOLD, Color(0.10, 0.08, 0.02)),
	]
	_mabar_btn = LobbyKit.hex_btn("◈ MABAR", Color(0.10, 0.70, 0.95), 16, Vector2(148, 48))
	_mabar_btn.pressed.connect(_toggle_mabar)
	hdr_right.append(_mabar_btn)
	var head := LobbyKit.sub_header("ludo", "LUDO 3D · CUP TIP", 28, hdr_right, func():
		if _view_mode == "sub_menu":
			_set_view_mode("map_select")
		else:
			back_requested.emit()
	)
	add_child(head)

	# --- TAHAP 1: LOBI UTAMA LUDO 3D (GESER PILIH MAP LUDO) ---
	_map_view = _build_map_carousel_view()
	add_child(_map_view)

	# --- TAHAP 2: SUB-MENU (PILIHAN WARNA, TIPE GAME, & DADU) ---
	_sub_view = _build_sub_menu_view()
	_sub_view.visible = false
	add_child(_sub_view)

func _build_map_carousel_view() -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 10)

	var panel := LobbyKit.hud_panel("PILIH MAP ARENA LUDO 3D · GESER KIRI / KANAN", GOLD, [
		LobbyKit.pill("LOBI UTAMA", ACCENT, Color(0.03, 0.08, 0.18)),
	])
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_child(panel)
	var col: VBoxContainer = panel.body
	col.add_theme_constant_override("separation", 8)

	# Baris geser utama: [◀] [Kartu Map Besar Bisa Di-Swipe] [▶]
	var car_row := HBoxContainer.new()
	car_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	car_row.add_theme_constant_override("separation", 10)
	col.add_child(car_row)

	var prev_b := LobbyKit.nav_btn("◀", Vector2(52, 84))
	prev_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev_b.pressed.connect(func(): _step_board(-1))
	car_row.add_child(prev_b)

	var swipe_zone := Control.new()
	swipe_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swipe_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	swipe_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	swipe_zone.gui_input.connect(_on_map_swipe_input)
	car_row.add_child(swipe_zone)

	_main_map_frame = LobbyKit.HexMediaFrame.new(GOLD, 28.0, 3.0, 0.55)
	_main_map_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swipe_zone.add_child(_main_map_frame)

	_main_map_tex = TextureRect.new()
	_main_map_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_main_map_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_main_map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_map_frame.content.add_child(_main_map_tex)

	var next_b := LobbyKit.nav_btn("▶", Vector2(52, 84))
	next_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_b.pressed.connect(func(): _step_board(1))
	car_row.add_child(next_b)

	# Info map terpilih + indikator titik halaman geser
	var info_row := HBoxContainer.new()
	info_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_theme_constant_override("separation", 10)
	col.add_child(info_row)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 2)
	info_row.add_child(info_vb)

	var title_line := HBoxContainer.new()
	title_line.add_theme_constant_override("separation", 8)
	info_vb.add_child(title_line)

	_main_map_title = UiTheme.label("CYBER SKY ISLAND", 22, Color(1, 1, 1), 6)
	_main_map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_line.add_child(_main_map_title)

	_main_map_status_pill = LobbyKit.pill("BAWAAN", UiTheme.COL_EMERALD, Color(0.03, 0.14, 0.08))
	title_line.add_child(_main_map_status_pill)

	_main_map_sub = UiTheme.label("Panggung langit futuristik dengan menara The Cup Tip", 13, Color(0.84, 0.95, 1.0), 3)
	_main_map_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_vb.add_child(_main_map_sub)

	var right_meta := VBoxContainer.new()
	right_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	right_meta.add_theme_constant_override("separation", 6)
	info_row.add_child(right_meta)

	_main_map_idx = UiTheme.label("1 / 3", 13, GOLD, 3)
	_main_map_idx.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_meta.add_child(_main_map_idx)

	_main_dots_box = HBoxContainer.new()
	_main_dots_box.alignment = BoxContainer.ALIGNMENT_END
	_main_dots_box.add_theme_constant_override("separation", 6)
	right_meta.add_child(_main_dots_box)

	# Tombol pilih map -> masuk ke sub-menu warna, tipe game, dan dadu
	_map_select_btn = LobbyKit.cta("PILIH MAP & ATUR MODE ▶", ACCENT, 74.0, 25)
	_map_select_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_select_btn.pressed.connect(_on_select_map_pressed)
	col.add_child(_map_select_btn)

	return wrap

func _build_sub_menu_view() -> Control:
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)

	# --- KOLOM KIRI: panggung gambar pion + pilih warna ---
	var left := LobbyKit.hud_panel("PILIHAN WARNA PION", ACCENT, [LobbyKit.pill("SUB-MENU", Color(0.92, 0.36, 0.14), Color(1, 1, 1))])
	left.size_flags_stretch_ratio = 1.0
	body.add_child(left)
	_team_title = left.title_label
	var lcol: VBoxContainer = left.body

	var stage_row := HBoxContainer.new()
	stage_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.add_theme_constant_override("separation", 6)
	lcol.add_child(stage_row)

	var prev_c := LobbyKit.nav_btn("◀", Vector2(40, 60))
	prev_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev_c.pressed.connect(func(): _pick_color_step(-1))
	stage_row.add_child(prev_c)

	_stage_frame = LobbyKit.HexMediaFrame.new(Color(0.14, 0.84, 1.0, 0.95), 24.0, 2.8, 0.50)
	_stage_frame.custom_minimum_size = Vector2(0, 165)
	stage_row.add_child(_stage_frame)

	_stage_pic = TextureRect.new()
	_stage_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_stage_frame.content.add_child(_stage_pic)

	var next_c := LobbyKit.nav_btn("▶", Vector2(40, 60))
	next_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_c.pressed.connect(func(): _pick_color_step(1))
	stage_row.add_child(next_c)

	var pill_mc := MarginContainer.new()
	pill_mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pill_mc.add_theme_constant_override("margin_left", 48)
	pill_mc.add_theme_constant_override("margin_right", 48)
	lcol.add_child(pill_mc)
	_stage_pill = LobbyKit.pill("★ KAMU", UiTheme.COL_GOLD, Color(1.0, 0.90, 0.34))
	_stage_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_pill.clip_text = true
	pill_mc.add_child(_stage_pill)

	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.04, 0.10, 0.24, 0.92), 16, Color(0.14, 0.78, 1.0, 0.65), 2, 0.25, 10))
	lcol.add_child(color_box)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	var clbl := UiTheme.label("WARNA PION KAMU", 14, Color(0.68, 0.92, 1.0), 4)
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cv.add_child(clbl)

	var bar := HBoxContainer.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_constant_override("separation", 10)
	cv.add_child(bar)
	for i in range(TeamColors.NAMES.size()):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 68)
		var p_tex: Texture2D = _load_pawn_color_icon(i)
		if p_tex != null:
			b.icon = p_tex
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("icon_max_width", 48)
		var cap_i: int = i
		b.pressed.connect(func(): _pick_color(cap_i))
		bar.add_child(b)
		_swatches[i] = b

	# --- KOLOM KANAN: map terpilih + tipe game + dadu + START ---
	var right := LobbyKit.hud_panel("TIPE GAME & DADU", GOLD)
	right.size_flags_stretch_ratio = 1.15
	body.add_child(right)
	var rcol: VBoxContainer = right.body

	var rscroll := ScrollContainer.new()
	rscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rcol.add_child(rscroll)
	var rin := VBoxContainer.new()
	rin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rin.add_theme_constant_override("separation", 10)
	rscroll.add_child(rin)

	# Banner map aktif + tombol kembali ganti map
	var map_bar := HBoxContainer.new()
	map_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_bar.add_theme_constant_override("separation", 8)
	rin.add_child(map_bar)

	var map_info_box := PanelContainer.new()
	map_info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_info_box.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.05, 0.11, 0.24), 14, GOLD, 2, 3, 8))
	map_bar.add_child(map_info_box)

	var miv := VBoxContainer.new()
	miv.add_theme_constant_override("separation", 2)
	map_info_box.add_child(miv)

	_board_title_lbl = UiTheme.label("CYBER SKY ISLAND", 16, Color(1, 1, 1), 5)
	_board_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	miv.add_child(_board_title_lbl)

	_board_sub_lbl = UiTheme.label("Panggung langit futuristik The Cup Tip", 11, Color(0.84, 0.95, 1.0), 2)
	_board_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_board_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	miv.add_child(_board_sub_lbl)

	_board_idx_lbl = UiTheme.label("MAP 1/3", 11, GOLD, 2)
	_board_idx_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	miv.add_child(_board_idx_lbl)

	_sub_back_btn = LobbyKit.hex_btn("◀ GANTI MAP", GOLD, 13, Vector2(138, 48))
	_sub_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sub_back_btn.pressed.connect(func(): _set_view_mode("map_select"))
	map_bar.add_child(_sub_back_btn)

	# Tipe Game: PEMAIN · FORMAT · AI LEVEL
	var cnt := _seg_row("PEMAIN :", UiTheme.COL_GOLD, false)
	rin.add_child(cnt[0])
	for entry in [[2, "2P · 1v1"], [4, "4P · vs 3 AI"]]:
		var n_p: int = int(entry[0])
		var b := _seg_btn(String(entry[1]))
		b.pressed.connect(func():
			_player_count = n_p
			_refresh_option_buttons()
		)
		(cnt[1] as HBoxContainer).add_child(b)
		_count_btns[n_p] = b

	var fmt := _seg_row("FORMAT :", UiTheme.COL_GOLD, false)
	rin.add_child(fmt[0])
	for entry in [[4, "KLASIK (4 PION)"], [2, "CEPAT (2 PION)"]]:
		var n_pw: int = int(entry[0])
		var b := _seg_btn(String(entry[1]))
		b.pressed.connect(func():
			_pawns_per_player = n_pw
			_refresh_option_buttons()
		)
		(fmt[1] as HBoxContainer).add_child(b)
		_format_btns[n_pw] = b

	var dsr := _seg_row("DADU :", Color(0.80, 0.56, 1.0), true)
	rin.add_child(dsr[0])
	_dice_row = dsr[1] as HBoxContainer

	var fsr := _seg_row("BENDERA :", Color(1.0, 0.56, 0.30), true)
	rin.add_child(fsr[0])
	_flag_row = fsr[1] as HBoxContainer

	var dfr := _seg_row("AI LEVEL :", UiTheme.COL_GOLD, false)
	rin.add_child(dfr[0])
	for entry in [["easy", "EASY"], ["normal", "NORMAL"], ["hard", "HARD"]]:
		var did: String = String(entry[0])
		var b := _seg_btn(String(entry[1]))
		b.pressed.connect(func():
			_state["diff"] = did
			state_changed.emit(_state.duplicate())
			_refresh_option_buttons()
		)
		(dfr[1] as HBoxContainer).add_child(b)
		_diff_btns[did] = b

	_summary_lbl = UiTheme.label("4 Pemain · Klasik 4 Pion · AI Normal", 12, Color(0.74, 0.94, 1.0), 3)
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rcol.add_child(_summary_lbl)

	_start_btn = LobbyKit.cta(START_TXT, ACCENT, 74.0, 26)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_on_start_pressed)
	rcol.add_child(_start_btn)

	return body

func _set_view_mode(mode_name: String) -> void:
	_view_mode = "sub_menu" if mode_name == "sub_menu" else "map_select"
	if _map_view != null:
		_map_view.visible = (_view_mode == "map_select")
	if _sub_view != null:
		_sub_view.visible = (_view_mode == "sub_menu")
	_refresh_option_buttons()

func _on_map_swipe_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed and _map_drag_id == -1:
			_map_drag_id = st.index
			_map_drag_start_x = st.position.x
			_map_drag_moved = false
		elif not st.pressed and st.index == _map_drag_id:
			var dx: float = st.position.x - _map_drag_start_x
			var was_moved: bool = _map_drag_moved
			_map_drag_id = -1
			_map_drag_moved = false
			if was_moved and absf(dx) >= 42.0:
				_step_board(-1 if dx > 0.0 else 1)
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _map_drag_id and absf(sd.position.x - _map_drag_start_x) >= 24.0:
			_map_drag_moved = true
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_map_drag_id = 99
				_map_drag_start_x = mb.position.x
				_map_drag_moved = false
			elif _map_drag_id == 99:
				var dx_m: float = mb.position.x - _map_drag_start_x
				var was_moved_m: bool = _map_drag_moved
				_map_drag_id = -1
				_map_drag_moved = false
				if was_moved_m and absf(dx_m) >= 42.0:
					_step_board(-1 if dx_m > 0.0 else 1)
	elif ev is InputEventMouseMotion and _map_drag_id == 99:
		var mm := ev as InputEventMouseMotion
		if absf(mm.position.x - _map_drag_start_x) >= 24.0:
			_map_drag_moved = true

func _on_select_map_pressed() -> void:
	var li: Dictionary = LudoCatalog.get_lock_info(_board_id)
	if not bool(li.get("unlocked", true)):
		var can_buy: bool = bool(li.get("can_buy", false))
		var buy_id: String = String(li.get("buy_id", ""))
		var rc: Node = get_node_or_null("/root/RankingClient")
		if can_buy and buy_id != "" and rc != null and rc.has_method("buy_cosmetic"):
			rc.call("buy_cosmetic", buy_id)
			if _main_map_sub != null:
				_main_map_sub.text = "Membuka papan DLC %s..." % LudoCatalog.get_board_title(_board_id)
		else:
			if _main_map_sub != null:
				_main_map_sub.text = String(li.get("hint", "Papan DLC ini masih terkunci."))
		return
	_state["map"] = _board_id
	state_changed.emit(_state.duplicate())
	_set_view_mode("sub_menu")

# Baris "LABEL : [segmen]" ala lobi Bomb. scroll=true -> segmen bisa digeser horizontal (daftar DLC panjang).
func _seg_row(label_txt: String, label_col: Color, scroll: bool) -> Array:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	var l := UiTheme.label(label_txt, 14, label_col, 5)
	l.custom_minimum_size = Vector2(92, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.05, 0.10, 0.22), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	row.add_child(seg)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	if scroll:
		var sc := ScrollContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.custom_minimum_size = Vector2(0, 42)
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		seg.add_child(sc)
		sc.add_child(hb)
	else:
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.add_child(hb)
	return [row, hb]

func _seg_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(84, 38)
	b.add_theme_font_size_override("font_size", 14)
	return b

# ---------------------------------------------------------------- DAFTAR PAPAN / DADU / BENDERA
func _rebuild_board_list() -> void:
	_board_ids = LudoCatalog.list_board_ids()
	if not _board_ids.has(_board_id) and not _board_ids.is_empty():
		_board_id = String(_board_ids[0])
	_rebuild_map_dots()

func _rebuild_map_dots() -> void:
	if _main_dots_box == null:
		return
	for ch in _main_dots_box.get_children():
		ch.queue_free()
	for idx in range(_board_ids.size()):
		var bid: String = String(_board_ids[idx])
		var active: bool = (bid == _board_id)
		var dot := Button.new()
		dot.focus_mode = Control.FOCUS_NONE
		dot.custom_minimum_size = Vector2(24 if active else 12, 10)
		var sb := StyleBoxFlat.new()
		sb.bg_color = GOLD if active else Color(0.32, 0.52, 0.78, 0.55)
		sb.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("normal", sb)
		dot.add_theme_stylebox_override("hover", sb)
		dot.add_theme_stylebox_override("pressed", sb)
		var cap_id: String = bid
		dot.pressed.connect(func():
			_board_id = cap_id
			_refresh_option_buttons()
		)
		_main_dots_box.add_child(dot)

func _step_board(dir: int) -> void:
	if _board_ids.is_empty():
		return
	var cur: int = maxi(0, _board_ids.find(_board_id))
	_board_id = String(_board_ids[(cur + dir + _board_ids.size()) % _board_ids.size()])
	_refresh_option_buttons()

func _rebuild_dice_buttons() -> void:
	if _dice_row == null:
		return
	for ch in _dice_row.get_children():
		ch.queue_free()
	_dice_btns.clear()

	var ids: Array = LudoCatalog.list_dice_ids()
	if not ids.has(_dice_id) and not ids.is_empty():
		_dice_id = String(ids[0])

	for did_v in ids:
		var did: String = String(did_v)
		var li: Dictionary = LudoCatalog.get_dice_lock_info(did)
		var unlocked: bool = bool(li.get("unlocked", true))
		var badge: String = String(li.get("badge", ""))
		var ttl: String = "🎲 " + LudoCatalog.get_dice_title(did).to_upper()
		if not unlocked and badge != "":
			ttl = "%s (%s)" % [ttl, badge]
		elif LudoCatalog.is_dlc_dice(did):
			ttl = "★ " + ttl
		var b := _seg_btn(ttl)
		b.size_flags_horizontal = Control.SIZE_FILL
		b.add_theme_font_size_override("font_size", 13)
		var cap_id: String = did
		b.pressed.connect(func():
			_dice_id = cap_id
			_refresh_option_buttons()
		)
		_dice_row.add_child(b)
		_dice_btns[did] = b

func _rebuild_flag_buttons() -> void:
	if _flag_row == null:
		return
	for ch in _flag_row.get_children():
		ch.queue_free()
	_flag_btns.clear()

	var ids: Array = LudoCatalog.list_flag_ids()
	if not ids.has(_flag_id) and not ids.is_empty():
		_flag_id = String(ids[0])

	for fid_v in ids:
		var fid: String = String(fid_v)
		var li: Dictionary = LudoCatalog.get_flag_lock_info(fid)
		var unlocked: bool = bool(li.get("unlocked", true))
		var badge: String = String(li.get("badge", ""))
		var ttl: String = "🚩 " + LudoCatalog.get_flag_title(fid).to_upper()
		if not unlocked and badge != "":
			ttl = "%s (%s)" % [ttl, badge]
		elif LudoCatalog.is_dlc_flag(fid):
			ttl = "★ " + ttl
		var b := _seg_btn(ttl)
		b.size_flags_horizontal = Control.SIZE_FILL
		b.add_theme_font_size_override("font_size", 13)
		var cap_id: String = fid
		b.pressed.connect(func():
			_flag_id = cap_id
			_refresh_option_buttons()
		)
		_flag_row.add_child(b)
		_flag_btns[fid] = b

# ---------------------------------------------------------------- AKSI
func _pick_color_step(dir: int) -> void:
	var n: int = TeamColors.NAMES.size()
	var cur: int = int(_state.get("pc", 0))
	for step in range(1, n + 1):
		var cand: int = (cur + dir * step + n * 4) % n
		if not _net_active() or _mabar_color_owner(cand).is_empty():
			_pick_color(cand)
			return

func _pick_color(idx: int) -> void:
	if _net_active():
		var owner: Dictionary = _mabar_color_owner(idx)
		if not owner.is_empty():
			if _summary_lbl != null:
				_summary_lbl.text = "Warna %s sudah dipakai %s — pilih warna lain!" % [TeamColors.color_name(idx).to_upper(), String(owner.get("name", "Pemain"))]
			return
	_state["pc"] = idx
	_state["ec"] = TeamColors.enemy_for(idx)
	if _net_active() and MabarNet.peer_id > 0:
		_mabar_peer_colors[MabarNet.peer_id] = idx
		_sync_peer_color_in_roster(MabarNet.peer_id, idx)
		MabarNet.send_packet({"t": "ludo_color", "color": idx})
	state_changed.emit(_state.duplicate())
	sync_state(_state)

func _on_start_pressed() -> void:
	var li: Dictionary = LudoCatalog.get_lock_info(_board_id)
	if not bool(li.get("unlocked", true)):
		var can_buy: bool = bool(li.get("can_buy", false))
		var buy_id: String = String(li.get("buy_id", ""))
		var rc: Node = get_node_or_null("/root/RankingClient")
		if can_buy and buy_id != "" and rc != null and rc.has_method("buy_cosmetic"):
			rc.call("buy_cosmetic", buy_id)
			if _summary_lbl != null:
				_summary_lbl.text = "Membeli papan DLC %s..." % LudoCatalog.get_board_title(_board_id)
		else:
			if _summary_lbl != null:
				_summary_lbl.text = String(li.get("hint", "Papan DLC ini masih terkunci."))
		return
	var dli: Dictionary = LudoCatalog.get_dice_lock_info(_dice_id)
	if not bool(dli.get("unlocked", true)):
		var can_buy_d: bool = bool(dli.get("can_buy", false))
		var buy_id_d: String = String(dli.get("buy_id", ""))
		var rc2: Node = get_node_or_null("/root/RankingClient")
		if can_buy_d and buy_id_d != "" and rc2 != null and rc2.has_method("buy_cosmetic"):
			rc2.call("buy_cosmetic", buy_id_d)
			if _summary_lbl != null:
				_summary_lbl.text = "Membeli skin dadu DLC %s..." % LudoCatalog.get_dice_title(_dice_id)
		else:
			if _summary_lbl != null:
				_summary_lbl.text = String(dli.get("hint", "Skin dadu DLC ini masih terkunci."))
		return
	var fli: Dictionary = LudoCatalog.get_flag_lock_info(_flag_id)
	if not bool(fli.get("unlocked", true)):
		var can_buy_f: bool = bool(fli.get("can_buy", false))
		var buy_id_f: String = String(fli.get("buy_id", ""))
		var rc3: Node = get_node_or_null("/root/RankingClient")
		if can_buy_f and buy_id_f != "" and rc3 != null and rc3.has_method("buy_cosmetic"):
			rc3.call("buy_cosmetic", buy_id_f)
			if _summary_lbl != null:
				_summary_lbl.text = "Membeli bendera DLC %s..." % LudoCatalog.get_flag_title(_flag_id)
		else:
			if _summary_lbl != null:
				_summary_lbl.text = String(fli.get("hint", "Bendera markas ini masih terkunci."))
		return
	var opts: Dictionary = {
		"player_count": _player_count,
		"pawns_per_player": _pawns_per_player,
		"board_id": _board_id,
		"dice_id": _dice_id,
		"flag_id": _flag_id,
	}
	if _net_active():
		# LM2: online — hanya host yang memulai; semua peserta menerima `start` lewat MabarNet.match_started
		if not MabarNet.is_host:
			if _summary_lbl != null:
				_summary_lbl.text = "Menunggu host memulai pertandingan..."
			return
		if LudoMabarScript.too_many(MabarNet.peers, _player_count):
			if _summary_lbl != null:
				_summary_lbl.text = "Pemain di room melebihi format ini — pilih 4 PEMAIN."
			return
		var teams: Dictionary = LudoMabarScript.assign_teams(MabarNet.peers, _player_count)
		var host_team: int = int(teams.get(MabarNet.peer_id, int(_state.get("pc", 0))))
		var peer_names: Dictionary = {}
		for p in MabarNet.peers:
			if p is Dictionary:
				peer_names[int(p.get("peerId", 0))] = String(p.get("name", "Player"))
		var match_token: String = "%s-%d" % [MabarNet.room_code if MabarNet.room_code != "" else "LUDO", Time.get_ticks_msec()]
		opts["mabar"] = {
			"peers": teams,
			"peer_names": peer_names,
			"host_peer": MabarNet.peer_id,
			"host_team": host_team,
			"match_token": match_token,
		}
		MabarNet.send_start(opts)
		return
	start_mode_requested.emit("ludo", opts)

# ---------------------------------------------------------------- SINKRON TAMPILAN
func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = clampi(int(_state.get("pc", 0)), 0, TeamColors.NAMES.size() - 1)
	var pal: Dictionary = TeamColors.palette(pc)

	# Gambar panggung berganti sesuai warna (dengan transisi singkat saat benar-benar berubah)
	if _stage_pic != null:
		var changed: bool = (pc != _stage_pc)
		_stage_pic.texture = _hero_texture(pc)
		if changed and _stage_pc >= 0 and is_inside_tree():
			_stage_pic.modulate = Color(1, 1, 1, 0.25)
			var tw: Tween = create_tween()
			tw.tween_property(_stage_pic, "modulate", Color(1, 1, 1, 1), 0.22)
		else:
			_stage_pic.modulate = Color(1, 1, 1, 1)
	_stage_pc = pc
	if _stage_frame != null:
		_stage_frame.set_frame_color(pal["glow"], 0.55)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", Color(pal["glow"]).lightened(0.6))
	if _stage_pill != null:
		_stage_pill.text = "★ KAMU · %s" % TeamColors.color_name(pc).to_upper()
		if _stage_pill is LobbyKit.HexPill:
			var hp := _stage_pill as LobbyKit.HexPill
			hp.hex_col = pal["main"]
			hp.fg_col = Color(1, 1, 1)
			hp.queue_redraw()

	_refresh_color_swatches()
	_refresh_option_buttons()

func _style_opt(b: Button, active: bool, col: Color) -> void:
	LobbyKit.style_segment(b, active, col)

func _refresh_option_buttons() -> void:
	for k in _count_btns.keys():
		_style_opt(_count_btns[k] as Button, int(k) == _player_count, Color(0.12, 0.56, 0.88))
	for k in _format_btns.keys():
		_style_opt(_format_btns[k] as Button, int(k) == _pawns_per_player, Color(0.14, 0.68, 0.42))
	for k in _dice_btns.keys():
		_style_opt(_dice_btns[k] as Button, String(k) == _dice_id, Color(0.56, 0.24, 0.84))
	for k in _flag_btns.keys():
		_style_opt(_flag_btns[k] as Button, String(k) == _flag_id, Color(0.86, 0.34, 0.16))
	var d_cur: String = String(_state.get("diff", "normal"))
	for k in _diff_btns.keys():
		_style_opt(_diff_btns[k] as Button, String(k) == d_cur, UiTheme.COL_GOLD)

	var li: Dictionary = LudoCatalog.get_lock_info(_board_id)
	var unlocked: bool = bool(li.get("unlocked", true))

	if _preview_tex != null:
		_preview_tex.texture = LudoCatalog.get_thumb_texture(_board_id)
	if _board_title_lbl != null:
		var ttl: String = LudoCatalog.get_board_title(_board_id).to_upper()
		var badge: String = String(li.get("badge", ""))
		if not unlocked and badge != "":
			ttl = "%s (%s)" % [ttl, badge]
		elif LudoCatalog.is_dlc_board(_board_id):
			ttl = "★ " + ttl
		_board_title_lbl.text = ttl
	if _board_sub_lbl != null:
		_board_sub_lbl.text = LudoCatalog.get_board_subtitle(_board_id)
	if _board_idx_lbl != null:
		_board_idx_lbl.text = "%d / %d" % [maxi(0, _board_ids.find(_board_id)) + 1, maxi(1, _board_ids.size())]
	if _board_frame != null:
		_board_frame.set_frame_color(Color(1.0, 0.78, 0.20) if unlocked else Color(0.62, 0.66, 0.74), 0.50)

	var dli: Dictionary = LudoCatalog.get_dice_lock_info(_dice_id)
	var d_unlocked: bool = bool(dli.get("unlocked", true))
	var fli: Dictionary = LudoCatalog.get_flag_lock_info(_flag_id)
	var f_unlocked: bool = bool(fli.get("unlocked", true))
	if _start_btn != null:
		if not unlocked:
			_start_btn.text = ("BUKA PAPAN (%d VP)" % int(li.get("cost_vp", 0))) if bool(li.get("can_buy", false)) else ("TERKUNCI (%s)" % String(li.get("badge", "DLC")))
		elif not d_unlocked:
			_start_btn.text = ("BUKA DADU (%d VP)" % int(dli.get("cost_vp", 0))) if bool(dli.get("can_buy", false)) else ("DADU (%s)" % String(dli.get("badge", "DLC")))
		elif not f_unlocked:
			_start_btn.text = ("BUKA BENDERA (%d VP)" % int(fli.get("cost_vp", 0))) if bool(fli.get("can_buy", false)) else ("BENDERA (%s)" % String(fli.get("badge", "BP/DLC")))
		else:
			_start_btn.text = START_TXT
		_start_btn.queue_redraw()
	_rebuild_map_dots()
	var b_tex: Texture2D = LudoCatalog.get_thumb_texture(_board_id)
	var b_ttl: String = LudoCatalog.get_board_title(_board_id).to_upper()
	var b_badge: String = String(li.get("badge", ""))
	if not unlocked and b_badge != "":
		b_ttl = "%s (%s)" % [b_ttl, b_badge]
	elif LudoCatalog.is_dlc_board(_board_id):
		b_ttl = "★ " + b_ttl
	var b_sub: String = LudoCatalog.get_board_subtitle(_board_id)
	var b_idx_str: String = "%d / %d" % [maxi(0, _board_ids.find(_board_id)) + 1, maxi(1, _board_ids.size())]
	if _main_map_tex != null:
		_main_map_tex.texture = b_tex
	if _main_map_title != null:
		_main_map_title.text = b_ttl
	if _main_map_sub != null:
		_main_map_sub.text = b_sub
	if _main_map_idx != null:
		_main_map_idx.text = b_idx_str
	if _main_map_frame != null:
		_main_map_frame.set_frame_color(GOLD if unlocked else Color(0.62, 0.66, 0.74), 0.55)
	if _main_map_status_pill != null:
		if not unlocked:
			_main_map_status_pill.text = b_badge if b_badge != "" else "TERKUNCI"
		elif LudoCatalog.is_dlc_board(_board_id):
			_main_map_status_pill.text = "DLC MAP"
		else:
			_main_map_status_pill.text = "BAWAAN"
	if _map_select_btn != null:
		if not unlocked:
			_map_select_btn.text = ("BUKA PAPAN (%d VP)" % int(li.get("cost_vp", 0))) if bool(li.get("can_buy", false)) else ("TERKUNCI (%s)" % b_badge)
		else:
			_map_select_btn.text = "PILIH MAP & ATUR MODE ▶"
		_map_select_btn.queue_redraw()
	_refresh_mabar_start(unlocked and d_unlocked and f_unlocked)
	if _summary_lbl != null:
		if not unlocked:
			_summary_lbl.text = String(li.get("hint", "Papan DLC terkunci"))
		elif not d_unlocked:
			_summary_lbl.text = String(dli.get("hint", "Skin dadu DLC terkunci"))
		elif not f_unlocked:
			_summary_lbl.text = String(fli.get("hint", "Bendera markas terkunci (DLC / Battle Pass)"))
		else:
			_summary_lbl.text = "%dP · %d Pion · %s · Dadu %s · Bendera %s" % [_player_count, _pawns_per_player, LudoCatalog.get_board_title(_board_id), LudoCatalog.get_dice_title(_dice_id), LudoCatalog.get_flag_title(_flag_id)]


# ---------------------------------------------------------------- LM2: MABAR (online)
func _net_active() -> bool:
	return MabarNet.is_online() and MabarNet.room_mode == "ludo" and not MabarNet.is_spectator

func _toggle_mabar() -> void:
	if _mabar_modal == null:
		_mabar_modal = LudoMabarScript.new()
		add_child(_mabar_modal)
	if _mabar_modal.visible:
		_mabar_modal.close()
		return
	_mabar_modal.open(int(_state.get("pc", 0)), _board_id, _player_count)

# tombol START mengikuti peran di room (host: START MABAR n/4, tamu: menunggu host)
func _refresh_mabar_start(all_unlocked: bool) -> void:
	if _mabar_btn != null:
		if _net_active():
			_mabar_btn.text = "● %s" % MabarNet.room_code
		else:
			_mabar_btn.text = "◈ MABAR"
	if _start_btn == null or not all_unlocked:
		return
	if _net_active():
		if MabarNet.is_host:
			_start_btn.text = "START MABAR (%d) »" % maxi(1, MabarNet.peers.size())
			_start_btn.disabled = false
		else:
			_start_btn.text = "MENUNGGU HOST MULAI..."
			_start_btn.disabled = true
	else:
		_start_btn.disabled = false
	_start_btn.queue_redraw()

func _sync_peer_color_in_roster(pid: int, col: int) -> void:
	for p in MabarNet.peers:
		if p is Dictionary and int(p.get("peerId", 0)) == pid:
			p["color"] = col

func _mabar_color_owner(color_idx: int) -> Dictionary:
	if not _net_active():
		return {}
	for p in MabarNet.peers:
		if not (p is Dictionary):
			continue
		var pid: int = int(p.get("peerId", 0))
		if pid <= 0 or pid == MabarNet.peer_id:
			continue
		var pcol: int = int(_mabar_peer_colors.get(pid, int(p.get("color", 0))))
		if pcol == color_idx:
			return {"peer_id": pid, "name": String(p.get("name", "Pemain"))}
	return {}

func _first_available_mabar_color() -> int:
	for c in range(TeamColors.NAMES.size()):
		if _mabar_color_owner(c).is_empty():
			return c
	return int(_state.get("pc", 0))

func _refresh_color_swatches() -> void:
	var pc: int = clampi(int(_state.get("pc", 0)), 0, TeamColors.NAMES.size() - 1)
	var online: bool = _net_active()
	for k in _swatches.keys():
		var idx: int = int(k)
		var b: Button = _swatches[k] as Button
		var ip: Dictionary = TeamColors.palette(idx)
		var base_lbl: String = TeamColors.short_name(idx).to_upper()
		if online:
			var owner: Dictionary = _mabar_color_owner(idx)
			if not owner.is_empty():
				var oname: String = String(owner.get("name", "Pemain")).substr(0, 9)
				b.disabled = true
				b.modulate = Color(0.58, 0.60, 0.68, 0.78)
				LobbyKit.style_swatch(b, ip["main"], false, "%s\n🔒 %s" % [base_lbl, oname])
			else:
				b.disabled = false
				b.modulate = Color(1, 1, 1, 1)
				LobbyKit.style_swatch(b, ip["main"], idx == pc, ("%s ★" % base_lbl) if idx == pc else base_lbl)
		else:
			b.disabled = false
			b.modulate = Color(1, 1, 1, 1)
			LobbyKit.style_swatch(b, ip["main"], idx == pc, base_lbl)

func _on_mabar_changed(_txt: String, connected: bool) -> void:
	if not connected:
		_mabar_peer_colors.clear()
	_refresh_color_swatches()
	_refresh_option_buttons()

func _on_mabar_roster(peers: Array, _specs: int) -> void:
	if not _net_active():
		_mabar_peer_colors.clear()
		_refresh_color_swatches()
		_refresh_option_buttons()
		return
	var alive: Dictionary = {}
	for p in peers:
		if not (p is Dictionary):
			continue
		var pid: int = int(p.get("peerId", 0))
		if pid <= 0:
			continue
		alive[pid] = true
		if not _mabar_peer_colors.has(pid):
			_mabar_peer_colors[pid] = clampi(int(p.get("color", 0)), 0, 3)
		else:
			p["color"] = int(_mabar_peer_colors[pid])
	for old_pid in _mabar_peer_colors.keys():
		if not alive.has(int(old_pid)):
			_mabar_peer_colors.erase(old_pid)

	# Pastikan warna lokal tidak bentrok dengan pemain yang sudah di room
	var my_pc: int = clampi(int(_state.get("pc", 0)), 0, 3)
	var conflict: Dictionary = _mabar_color_owner(my_pc)
	if not conflict.is_empty():
		var avail: int = _first_available_mabar_color()
		if avail != my_pc:
			_state["pc"] = avail
			_state["ec"] = TeamColors.enemy_for(avail)
			my_pc = avail
			state_changed.emit(_state.duplicate())
	if MabarNet.peer_id > 0:
		_mabar_peer_colors[MabarNet.peer_id] = my_pc
		_sync_peer_color_in_roster(MabarNet.peer_id, my_pc)
		MabarNet.send_packet({"t": "ludo_color", "color": my_pc})
	sync_state(_state)

func _on_mabar_packet(pkt: Dictionary) -> void:
	if not _net_active():
		return
	if String(pkt.get("t", "")) != "ludo_color":
		return
	var from_pid: int = int(pkt.get("from", 0))
	var col: int = clampi(int(pkt.get("color", 0)), 0, 3)
	if from_pid <= 0:
		return
	_mabar_peer_colors[from_pid] = col
	_sync_peer_color_in_roster(from_pid, col)
	# Bila terjadi race dua pemain memilih warna sama, peerId lebih besar otomatis bergeser ke warna tersedia
	if from_pid != MabarNet.peer_id and col == int(_state.get("pc", 0)) and MabarNet.peer_id > from_pid:
		var avail: int = _first_available_mabar_color()
		if avail != col:
			_pick_color(avail)
			return
	_refresh_color_swatches()

# `start` dari host (diterima semua peserta termasuk host): tambahkan info peran lokal lalu mulai
func _on_mabar_match_started(opts: Dictionary) -> void:
	if MabarNet.room_mode != "ludo" or MabarNet.is_spectator:
		return
	var o: Dictionary = opts.duplicate(true)
	var mb: Dictionary = {}
	if o.get("mabar") is Dictionary:
		mb = o["mabar"]
	mb["net_role"] = "host" if MabarNet.is_host else "guest"
	mb["my_peer"] = MabarNet.peer_id
	o["mabar"] = mb
	if _mabar_modal != null:
		_mabar_modal.visible = false
	start_mode_requested.emit("ludo", o)

