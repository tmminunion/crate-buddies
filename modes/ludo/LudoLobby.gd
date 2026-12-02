extends VBoxContainer
# LudoLobby.gd — Lobi terisolasi untuk mode LUDO 3D · THE CUP TIP (modular JSON + DLC).
# Membaca daftar papan dari LudoCatalog (res://modes/ludo/boards/*.json + user://dlc/ludo/*.json).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const LudoCatalog = preload("res://modes/ludo/LudoCatalog.gd")

const ACCENT: Color = Color(0.24, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.84, 0.20)
const EMERALD: Color = Color(0.16, 0.96, 0.60)
const PAWN_ICON_BASES: Array = ["pawn_biru", "pawn_merah", "pawn_kuning", "pawn_hijau"]

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": "sky_island", "diff": "normal", "pc": 0, "ec": 1}
var _player_count: int = 4     # 2 (1v1 Diagonal) | 4 (4 Pemain)
var _pawns_per_player: int = 4 # 4 (Klasik) | 2 (Cepat)
var _board_id: String = LudoCatalog.DEFAULT_BOARD_ID
var _dice_id: String = LudoCatalog.DEFAULT_DICE_ID
var _flag_id: String = LudoCatalog.DEFAULT_FLAG_ID

var _swatches: Dictionary = {}
var _count_btns: Dictionary = {}
var _format_btns: Dictionary = {}
var _board_row: HBoxContainer = null
var _board_btns: Dictionary = {}
var _dice_row: HBoxContainer = null
var _dice_btns: Dictionary = {}
var _flag_row: HBoxContainer = null
var _flag_btns: Dictionary = {}
var _diff_btns: Dictionary = {}
var _preview_tex: TextureRect = null
var _board_sub_lbl: Label = null
var _summary_lbl: Label = null
var _start_btn: Button = null

const PAWN_COLOR_ICONS: Dictionary = {
	0: "res://assets/ludo/pawn_blue.jpg",
	1: "res://assets/ludo/pawn_red.jpg",
	2: "res://assets/ludo/pawn_yellow.jpg",
	3: "res://assets/ludo/pawn_green.jpg",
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

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	_connect_dlc()
	_rebuild_board_buttons()
	_rebuild_dice_buttons()
	_rebuild_flag_buttons()
	sync_state(_state)

func _connect_dlc() -> void:
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_signal("dlc_updated") and not dlc.dlc_updated.is_connected(_on_dlc_updated):
		dlc.dlc_updated.connect(_on_dlc_updated)

func _on_dlc_updated() -> void:
	_rebuild_board_buttons()
	_rebuild_dice_buttons()
	_rebuild_flag_buttons()
	_refresh_option_buttons()

func _build_ui() -> void:
	var hdr_right: Array = [
		LobbyKit.pill("PAPAN 3D · DLC JSON", UiTheme.COL_CYAN, Color(1, 1, 1)),
		LobbyKit.pill("DADU & STRATEGI", GOLD, Color(0.10, 0.08, 0.02)),
	]
	var head := LobbyKit.sub_header("ludo", "LUDO 3D · CUP TIP", 28, hdr_right, func(): back_requested.emit())
	add_child(head)

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	# --- KOLOM KIRI: Preview Papan + Pilihan Warna Pion ---
	var left_c := LobbyKit.panel(ACCENT, 14, 16)
	left_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_c.size_flags_stretch_ratio = 1.0
	body.add_child(left_c)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 8)
	left_c.add_child(lv)

	var l_hdr := UiTheme.label("PAPAN ARENA LUDO 3D", 14, GOLD, 4)
	l_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lv.add_child(l_hdr)

	var img_box := PanelContainer.new()
	img_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	img_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img_box.custom_minimum_size = Vector2(0, 162)
	var img_sb := StyleBoxFlat.new()
	img_sb.bg_color = Color(0.03, 0.08, 0.20, 0.92)
	img_sb.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.72)
	img_sb.set_border_width_all(2)
	img_sb.set_corner_radius_all(12)
	img_sb.set_content_margin_all(4)
	img_box.add_theme_stylebox_override("panel", img_sb)
	lv.add_child(img_box)

	_preview_tex = TextureRect.new()
	_preview_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img_box.add_child(_preview_tex)

	_board_sub_lbl = UiTheme.label("Panggung langit futuristik dengan menara The Cup Tip", 12, Color(0.84, 0.95, 1.0), 2)
	_board_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_board_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(_board_sub_lbl)

	var col_hdr := UiTheme.label("PILIH WARNA PION CUP TIP", 13, Color(0.86, 0.94, 1.0), 3)
	col_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lv.add_child(col_hdr)

	var sw_row := HBoxContainer.new()
	sw_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sw_row.add_theme_constant_override("separation", 8)
	lv.add_child(sw_row)

	for i in range(4):
		var cname: String = TeamColors.short_name(i).to_upper()
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = cname
		var p_tex: Texture2D = _load_pawn_color_icon(i)
		if p_tex != null:
			b.icon = p_tex
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cap_i: int = i
		b.pressed.connect(func():
			_state["pc"] = cap_i
			_state["ec"] = TeamColors.enemy_for(cap_i)
			state_changed.emit(_state.duplicate())
			sync_state(_state)
		)
		sw_row.add_child(b)
		_swatches[i] = b

	var rules_l := UiTheme.label("• Angka 6 membuka pion & bonus lempar. Makan pion lawan = bonus!\n• Papan modular JSON: map baru bisa ditambah langsung lewat DLC.", 11, Color(0.76, 0.88, 1.0), 2)
	rules_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rules_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(rules_l)

	# --- KOLOM KANAN: Pengaturan Match + Pilih Map JSON/DLC + Tombol Mulai ---
	var right_c := LobbyKit.panel(GOLD, 14, 16)
	right_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_c.size_flags_stretch_ratio = 1.15
	body.add_child(right_c)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 9)
	right_c.add_child(rv)

	# 1. Jumlah Pemain
	rv.add_child(_sec_lbl("JUMLAH PEMAIN"))
	var cnt_row := HBoxContainer.new()
	cnt_row.add_theme_constant_override("separation", 8)
	rv.add_child(cnt_row)
	for entry in [[2, "2 PEMAIN (1v1)"], [4, "4 PEMAIN (1 vs 3 AI)"]]:
		var n_p: int = int(entry[0])
		var b := Button.new()
		b.text = String(entry[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_player_count = n_p
			_refresh_option_buttons()
		)
		cnt_row.add_child(b)
		_count_btns[n_p] = b

	# 2. Format Pion
	rv.add_child(_sec_lbl("FORMAT PERMAINAN"))
	var fmt_row := HBoxContainer.new()
	fmt_row.add_theme_constant_override("separation", 8)
	rv.add_child(fmt_row)
	for entry in [[4, "KLASIK (4 PION)"], [2, "CEPAT (2 PION)"]]:
		var n_pw: int = int(entry[0])
		var b := Button.new()
		b.text = String(entry[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_pawns_per_player = n_pw
			_refresh_option_buttons()
		)
		fmt_row.add_child(b)
		_format_btns[n_pw] = b

	# 3. Pilihan Map Papan 3D (Dinamis dari JSON Bawaan + DLC)
	rv.add_child(_sec_lbl("PILIH PAPAN 3D (JSON · DLC)"))
	var board_sc := ScrollContainer.new()
	board_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_sc.custom_minimum_size = Vector2(0, 48)
	board_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(board_sc)

	_board_row = HBoxContainer.new()
	_board_row.add_theme_constant_override("separation", 8)
	board_sc.add_child(_board_row)

	# 3b. Pilihan Skin Dadu 3D (Bawaan + DLC Texture)
	rv.add_child(_sec_lbl("SKIN DADU 3D (DLC TEXTURE)"))
	var dice_sc := ScrollContainer.new()
	dice_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dice_sc.custom_minimum_size = Vector2(0, 44)
	dice_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(dice_sc)

	_dice_row = HBoxContainer.new()
	_dice_row.add_theme_constant_override("separation", 8)
	dice_sc.add_child(_dice_row)

	# 3c. Pilihan Bendera Markas 3D (Bawaan + DLC / Battle Pass)
	rv.add_child(_sec_lbl("BENDERA MARKAS (DLC / BATTLE PASS)"))
	var flag_sc := ScrollContainer.new()
	flag_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flag_sc.custom_minimum_size = Vector2(0, 44)
	flag_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(flag_sc)

	_flag_row = HBoxContainer.new()
	_flag_row.add_theme_constant_override("separation", 8)
	flag_sc.add_child(_flag_row)

	# 4. AI Level
	rv.add_child(_sec_lbl("LEVEL AI LAWAN"))
	var df_row := HBoxContainer.new()
	df_row.add_theme_constant_override("separation", 8)
	rv.add_child(df_row)
	for entry in [["easy", "EASY"], ["normal", "NORMAL"], ["hard", "HARD"]]:
		var did: String = String(entry[0])
		var b := Button.new()
		b.text = String(entry[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_state["diff"] = did
			state_changed.emit(_state.duplicate())
			_refresh_option_buttons()
		)
		df_row.add_child(b)
		_diff_btns[did] = b

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)

	_summary_lbl = UiTheme.label("4 Pemain · Klasik 4 Pion · AI Normal", 12, Color(0.74, 0.94, 1.0), 2)
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_summary_lbl)

	_start_btn = LobbyKit.cta("MULAI LUDO 3D ▶", ACCENT, 58.0, 21)
	_start_btn.pressed.connect(_on_start_pressed)
	rv.add_child(_start_btn)

func _rebuild_board_buttons() -> void:
	if _board_row == null:
		return
	for ch in _board_row.get_children():
		ch.queue_free()
	_board_btns.clear()

	var ids: Array = LudoCatalog.list_board_ids()
	if not ids.has(_board_id) and not ids.is_empty():
		_board_id = String(ids[0])

	for bid_v in ids:
		var bid: String = String(bid_v)
		var li: Dictionary = LudoCatalog.get_lock_info(bid)
		var unlocked: bool = bool(li.get("unlocked", true))
		var badge: String = String(li.get("badge", ""))
		var ttl: String = LudoCatalog.get_board_title(bid).to_upper()
		if not unlocked and badge != "":
			ttl = "%s (%s)" % [ttl, badge]
		elif LudoCatalog.is_dlc_board(bid):
			ttl = "★ " + ttl
		var b := Button.new()
		b.text = ttl
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(142, 40)
		b.add_theme_font_size_override("font_size", 12)
		var cap_id: String = bid
		b.pressed.connect(func():
			_board_id = cap_id
			_refresh_option_buttons()
		)
		_board_row.add_child(b)
		_board_btns[bid] = b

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
		var b := Button.new()
		b.text = ttl
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(130, 36)
		b.add_theme_font_size_override("font_size", 11)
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
		var b := Button.new()
		b.text = ttl
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(132, 36)
		b.add_theme_font_size_override("font_size", 11)
		var cap_id: String = fid
		b.pressed.connect(func():
			_flag_id = cap_id
			_refresh_option_buttons()
		)
		_flag_row.add_child(b)
		_flag_btns[fid] = b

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
	start_mode_requested.emit("ludo", {
		"player_count": _player_count,
		"pawns_per_player": _pawns_per_player,
		"board_id": _board_id,
		"dice_id": _dice_id,
		"flag_id": _flag_id,
	})

static func _load_pawn_color_icon(idx: int) -> Texture2D:
	var base: String = String(PAWN_ICON_BASES[clampi(idx, 0, PAWN_ICON_BASES.size() - 1)])
	for ext in ["jpg", "png", "webp"]:
		var path: String = "res://assets/ludo/%s.%s" % [base, ext]
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null

func _sec_lbl(t: String) -> Label:
	var l := UiTheme.label(t, 12, GOLD, 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = clampi(int(_state.get("pc", 0)), 0, 3)
	for k in _swatches.keys():
		var idx: int = int(k)
		var b: Button = _swatches[k] as Button
		var cval: Color = (TeamColors.palette(idx)["main"] as Color)
		var sel: bool = (idx == pc)
		LobbyKit.style_swatch(b, cval, sel, TeamColors.short_name(idx).to_upper())
	_refresh_option_buttons()

func _style_opt(b: Button, active: bool, col: Color) -> void:
	LobbyKit.style_segment(b, active, col)

func _refresh_option_buttons() -> void:
	for k in _count_btns.keys():
		_style_opt(_count_btns[k] as Button, int(k) == _player_count, Color(0.12, 0.56, 0.88))
	for k in _format_btns.keys():
		_style_opt(_format_btns[k] as Button, int(k) == _pawns_per_player, Color(0.14, 0.68, 0.42))
	for k in _board_btns.keys():
		_style_opt(_board_btns[k] as Button, String(k) == _board_id, Color(0.76, 0.48, 0.10))
	for k in _dice_btns.keys():
		_style_opt(_dice_btns[k] as Button, String(k) == _dice_id, Color(0.56, 0.24, 0.84))
	for k in _flag_btns.keys():
		_style_opt(_flag_btns[k] as Button, String(k) == _flag_id, Color(0.86, 0.34, 0.16))
	var d_cur: String = String(_state.get("diff", "normal"))
	for k in _diff_btns.keys():
		_style_opt(_diff_btns[k] as Button, String(k) == d_cur, Color(0.86, 0.52, 0.12))

	if _preview_tex != null:
		_preview_tex.texture = LudoCatalog.get_thumb_texture(_board_id)
	if _board_sub_lbl != null:
		_board_sub_lbl.text = "%s — %s" % [LudoCatalog.get_board_title(_board_id), LudoCatalog.get_board_subtitle(_board_id)]

	var li: Dictionary = LudoCatalog.get_lock_info(_board_id)
	var unlocked: bool = bool(li.get("unlocked", true))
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
			_start_btn.text = "MULAI LUDO 3D ▶"
		_start_btn.queue_redraw()
	if _summary_lbl != null:
		if not unlocked:
			_summary_lbl.text = String(li.get("hint", "Papan DLC terkunci"))
		elif not d_unlocked:
			_summary_lbl.text = String(dli.get("hint", "Skin dadu DLC terkunci"))
		elif not f_unlocked:
			_summary_lbl.text = String(fli.get("hint", "Bendera markas terkunci (DLC / Battle Pass)"))
		else:
			_summary_lbl.text = "%dP · %d Pion · %s · Dadu %s · Bendera %s" % [_player_count, _pawns_per_player, LudoCatalog.get_board_title(_board_id), LudoCatalog.get_dice_title(_dice_id), LudoCatalog.get_flag_title(_flag_id)]
