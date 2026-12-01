extends VBoxContainer
# ProfilePage.gd — Halaman Profil Pemain penuh layar bergaya Cyberpunk Esports.
# Fitur: edit nama (user://profile.cfg), pilih 50 Avatar Profil (5 Tab ringan × 10 Avatar,
# sebagian terkunci sebagai Gift) + 6 Bingkai Neon, warna tim favorit, Dompet & Statistik.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const PlayerWallet = preload("res://scripts/PlayerWallet.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")

const NEON: Color = Color(0.18, 0.88, 1.0)

signal back_requested
signal profile_updated
signal color_selected(color_idx: int)

var _color_idx: int = 0
var _sel_avatar: String = "av_01"
var _sel_frame: String = "cyan"
var _active_tab: int = 0

var _avatar_ring: PanelContainer
var _avatar_tex: TextureRect
var _avatar_title_lbl: Label
var _avatar_rarity_pill: Label
var _unlock_pill: Label
var _name_display: Label
var _rank_pill: Label
var _name_input: LineEdit
var _save_status: Label
var _coins_lbl: Label
var _gems_lbl: Label
var _wave_lbl: Label
var _trophy_lbl: Label
var _tab_meta_lbl: Label
var _swatches: Dictionary = {}
var _frame_btns: Dictionary = {}
var _tab_btns: Dictionary = {}
var _avatar_grid: GridContainer
var _avatar_tiles: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_signal("profile_synced") and not rc.profile_synced.is_connected(_on_server_profile_synced):
		rc.profile_synced.connect(_on_server_profile_synced)
	if rc != null and rc.has_signal("profile_bootstrapped") and not rc.profile_bootstrapped.is_connected(_on_server_profile_bootstrapped):
		rc.profile_bootstrapped.connect(_on_server_profile_bootstrapped)
	refresh(_color_idx)

func _sync_profile_online() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_method("set_profile"):
		rc.set_profile(PlayerProfile.player_name(), _color_idx, _sel_avatar, _sel_frame)
	if rc.has_method("sync_profile_to_server"):
		if _save_status != null:
			_save_status.text = "Menyinkronkan profil ke server..."
			_save_status.add_theme_color_override("font_color", NEON)
		rc.sync_profile_to_server()

func _on_server_profile_synced(ok: bool, _pl: Dictionary) -> void:
	if _save_status == null:
		return
	if ok:
		_save_status.text = "✓ Tersimpan & tersinkron ke server!"
		_save_status.add_theme_color_override("font_color", UiTheme.COL_GREEN)
	else:
		_save_status.text = "✓ Tersimpan lokal (offline · akan sync saat online)"
		_save_status.add_theme_color_override("font_color", UiTheme.COL_GOLD)

func _neon_panel(bg: Color, radius: int, border: Color, bw: int = 2, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.shadow_color = Color(border.r, border.g, border.b, 0.28)
	sb.shadow_size = 10
	sb.set_content_margin_all(pad)
	return sb

func _build_ui() -> void:
	# 1. Header Bar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)

	var back := LobbyKit.cyber_back("KEMBALI", NEON, Vector2(154, 48))
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)

	var title := UiTheme.label("PROFIL & AVATAR PEMAIN", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	_rank_pill = UiTheme.pill("★ LV.12 · ROOKIE PLAYER", Color(0.08, 0.22, 0.44), UiTheme.COL_GOLD)
	head.add_child(_rank_pill)

	# 2. Body 2 Kolom Full-Height
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	# ---------------- KIRI: Preview Avatar + Edit Nama + Statistik + Warna Tim ----------------
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.88
	left.add_theme_stylebox_override("panel", _neon_panel(Color(0.04, 0.09, 0.20, 0.94), 22, Color(NEON.r, NEON.g, NEON.b, 0.78), 3, 14))
	body.add_child(left)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 9)
	left.add_child(lv)

	# Preview Avatar Besar + Nama & Rarity
	var top_card := HBoxContainer.new()
	top_card.alignment = BoxContainer.ALIGNMENT_CENTER
	top_card.add_theme_constant_override("separation", 14)
	lv.add_child(top_card)

	_avatar_ring = PanelContainer.new()
	_avatar_ring.custom_minimum_size = Vector2(126, 126)
	_avatar_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_avatar_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	top_card.add_child(_avatar_ring)

	_avatar_tex = TextureRect.new()
	_avatar_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_avatar_ring.add_child(_avatar_tex)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_col.add_theme_constant_override("separation", 5)
	top_card.add_child(info_col)

	_name_display = UiTheme.label(PlayerProfile.player_name(), 25, Color(1, 1, 1), 6)
	_name_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_col.add_child(_name_display)

	_avatar_title_lbl = UiTheme.label("Cyber Rookie", 15, Color(0.68, 0.92, 1.0), 4)
	_avatar_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_col.add_child(_avatar_title_lbl)

	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 6)
	info_col.add_child(badge_row)
	_avatar_rarity_pill = UiTheme.pill("COMMON", Color(0.24, 0.36, 0.56), Color(1, 1, 1))
	badge_row.add_child(_avatar_rarity_pill)
	_unlock_pill = UiTheme.pill("26/50 TERBUKA", Color(0.08, 0.36, 0.48), Color(0.88, 0.98, 1.0))
	badge_row.add_child(_unlock_pill)

	# Kotak Edit Nama Pemain
	var edit_box := PanelContainer.new()
	edit_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_box.add_theme_stylebox_override("panel", _neon_panel(Color(0.06, 0.13, 0.26, 0.95), 16, Color(NEON.r, NEON.g, NEON.b, 0.60), 2, 10))
	lv.add_child(edit_box)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 6)
	edit_box.add_child(ev)
	ev.add_child(UiTheme.label("UBAH NAMA PEMAIN (MAKS %d KARAKTER)" % PlayerProfile.MAX_NAME, 13, UiTheme.COL_GOLD, 4))

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 8)
	ev.add_child(input_row)

	_name_input = LineEdit.new()
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0, 46)
	_name_input.max_length = PlayerProfile.MAX_NAME
	_name_input.placeholder_text = "Ketik nama kamu..."
	_name_input.text = PlayerProfile.player_name()
	_name_input.add_theme_font_size_override("font_size", 18)
	_name_input.add_theme_color_override("font_color", Color(1, 1, 1))
	_name_input.add_theme_color_override("font_placeholder_color", Color(0.55, 0.68, 0.84))
	_name_input.add_theme_stylebox_override("normal", _neon_panel(Color(0.03, 0.07, 0.16, 0.98), 12, NEON, 2, 8))
	_name_input.add_theme_stylebox_override("focus", _neon_panel(Color(0.05, 0.11, 0.24, 0.98), 12, UiTheme.COL_GOLD, 3, 8))
	_name_input.text_submitted.connect(func(_t: String): _on_save_name())
	input_row.add_child(_name_input)

	var reroll_btn := UiTheme.btn("🎲 ACAK", Color(0.56, 0.28, 0.92), 16, Vector2(106, 46))
	reroll_btn.pressed.connect(_on_reroll_profile)
	input_row.add_child(reroll_btn)

	var save_btn := UiTheme.btn("SIMPAN", UiTheme.COL_GREEN, 17, Vector2(114, 46))
	save_btn.pressed.connect(_on_save_name)
	input_row.add_child(save_btn)

	_save_status = UiTheme.label("Avatar & nama otomatis tersimpan lokal", 11, UiTheme.COL_MUTED)
	ev.add_child(_save_status)

	# Statistik & Dompet Ringkas (4 kartu sejajar)
	var stat_row := HBoxContainer.new()
	stat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_row.add_theme_constant_override("separation", 8)
	lv.add_child(stat_row)
	var c_coin := _make_stat_card("KOIN", "125.000", UiTheme.COL_GOLD)
	_coins_lbl = c_coin["val"]; stat_row.add_child(c_coin["panel"])
	var c_gem := _make_stat_card("PERMATA", "2.500", NEON)
	_gems_lbl = c_gem["val"]; stat_row.add_child(c_gem["panel"])
	var c_wave := _make_stat_card("WAVE", "0", Color(0.20, 0.94, 0.56))
	_wave_lbl = c_wave["val"]; stat_row.add_child(c_wave["panel"])
	var c_tr := _make_stat_card("PIALA", "0", Color(1.0, 0.68, 0.16))
	_trophy_lbl = c_tr["val"]; stat_row.add_child(c_tr["panel"])

	# Warna Tim Favorit
	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", _neon_panel(Color(0.06, 0.13, 0.26, 0.95), 16, Color(NEON.r, NEON.g, NEON.b, 0.55), 2, 10))
	lv.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("WARNA TIM FAVORIT", 13, UiTheme.COL_GOLD, 4))
	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 8)
	cv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size = Vector2(0, 48)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_color_idx = idx_cap
			_refresh_colors()
			color_selected.emit(idx_cap)
			_sync_profile_online()
		)
		color_bar.add_child(sw)
		_swatches[i] = sw

	var l_grow := Control.new()
	l_grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(l_grow)

	var done_btn := UiTheme.btn("SELESAI & KEMBALI ▶", UiTheme.COL_GREEN, 22, Vector2(0, 58))
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.pressed.connect(func():
		_on_save_name()
		back_requested.emit()
	)
	lv.add_child(done_btn)

	# ---------------- KANAN: Pilih Bingkai Neon + 5 Tab Ringan (10 Avatar / Tab) ----------------
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.18
	right.add_theme_stylebox_override("panel", _neon_panel(Color(0.04, 0.09, 0.20, 0.94), 22, Color(NEON.r, NEON.g, NEON.b, 0.78), 3, 14))
	body.add_child(right)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)

	# Baris Pilih Bingkai Neon (6 warna)
	var frame_hdr := HBoxContainer.new()
	frame_hdr.add_theme_constant_override("separation", 8)
	rv.add_child(frame_hdr)
	frame_hdr.add_child(UiTheme.label("BINGKAI NEON:", 14, UiTheme.COL_GOLD, 4))
	for f in AvatarCatalog.FRAMES:
		var fid: String = String(f["id"])
		var fcol: Color = f["col"]
		var fb := Button.new()
		fb.focus_mode = Control.FOCUS_NONE
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(0, 34)
		fb.text = String(f["name"]).split(" ")[0].to_upper()
		fb.add_theme_font_size_override("font_size", 12)
		fb.pressed.connect(func():
			_sel_frame = fid
			PlayerProfile.set_frame_id(fid)
			_refresh_avatar_preview()
			_refresh_frame_btns()
			profile_updated.emit()
			_sync_profile_online()
		)
		frame_hdr.add_child(fb)
		_frame_btns[fid] = {"btn": fb, "col": fcol}

	# Header Info Tab + 5 Tab (10 Avatar per tab, tanpa tab SEMUA agar ringan)
	var tab_hdr := HBoxContainer.new()
	tab_hdr.add_theme_constant_override("separation", 8)
	rv.add_child(tab_hdr)
	tab_hdr.add_child(UiTheme.label("GALERI AVATAR (10 / TAB)", 14, UiTheme.COL_GOLD, 4))
	_tab_meta_lbl = UiTheme.label("10 Terbuka · 0 Gift", 12, Color(0.68, 0.88, 1.0), 3)
	_tab_meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tab_hdr.add_child(_tab_meta_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	rv.add_child(tab_row)
	for ti in range(AvatarCatalog.TABS.size()):
		var tinfo: Dictionary = AvatarCatalog.TABS[ti]
		var tb := Button.new()
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 36)
		tb.text = String(tinfo["label"])
		tb.add_theme_font_size_override("font_size", 12)
		var idx_cap: int = ti
		tb.pressed.connect(func():
			if _active_tab == idx_cap:
				return
			_active_tab = idx_cap
			_rebuild_avatar_grid()
			_refresh_tab_btns()
		)
		tab_row.add_child(tb)
		_tab_btns[ti] = tb

	# Grid Ringan 5 Kolom × 2 Baris (10 Avatar, pas layar tanpa perlu scroll berat)
	_avatar_grid = GridContainer.new()
	_avatar_grid.columns = 5
	_avatar_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_avatar_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_avatar_grid.add_theme_constant_override("h_separation", 8)
	_avatar_grid.add_theme_constant_override("v_separation", 8)
	rv.add_child(_avatar_grid)

	_rebuild_avatar_grid()

func _rebuild_avatar_grid() -> void:
	if _avatar_grid == null:
		return
	for ch in _avatar_grid.get_children():
		ch.queue_free()
	_avatar_tiles.clear()

	var items: Array = AvatarCatalog.get_tab_avatars(_active_tab)
	var unlocked_in_tab: int = 0
	var locked_in_tab: int = 0

	for av in items:
		var aid: String = String(av["id"])
		var aname: String = String(av["name"])
		var rar: String = String(av["rarity"])
		var rcol: Color = AvatarCatalog.rarity_color(rar)
		var is_unlocked: bool = PlayerProfile.is_avatar_unlocked(aid)
		var gtag: String = AvatarCatalog.gift_tag(aid)
		if is_unlocked:
			unlocked_in_tab += 1
		else:
			locked_in_tab += 1

		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(0, 118)
		_avatar_grid.add_child(tile)

		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 3)
		tile.add_child(tv)

		var pic_wrap := PanelContainer.new()
		pic_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pic_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pic_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var pw_sb := StyleBoxFlat.new()
		pw_sb.bg_color = Color(0.05, 0.10, 0.22)
		pw_sb.set_corner_radius_all(12)
		pic_wrap.add_theme_stylebox_override("panel", pw_sb)
		tv.add_child(pic_wrap)

		var tex := TextureRect.new()
		tex.texture = AvatarCatalog.load_avatar(aid)
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if not is_unlocked:
			tex.modulate = Color(0.34, 0.38, 0.48, 0.86)
		pic_wrap.add_child(tex)

		if not is_unlocked:
			var lock_ov := ColorRect.new()
			lock_ov.color = Color(0.02, 0.05, 0.12, 0.45)
			lock_ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pic_wrap.add_child(lock_ov)

			var lock_center := CenterContainer.new()
			lock_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pic_wrap.add_child(lock_center)

			var lock_box := PanelContainer.new()
			var lb_sb := StyleBoxFlat.new()
			lb_sb.bg_color = Color(0.10, 0.07, 0.02, 0.90)
			lb_sb.border_color = UiTheme.COL_GOLD
			lb_sb.set_border_width_all(2)
			lb_sb.set_corner_radius_all(8)
			lb_sb.content_margin_left = 7; lb_sb.content_margin_right = 7
			lb_sb.content_margin_top = 3; lb_sb.content_margin_bottom = 3
			lock_box.add_theme_stylebox_override("panel", lb_sb)
			lock_center.add_child(lock_box)

			var lock_lbl := UiTheme.label("🔒 %s" % gtag, 10, UiTheme.COL_GOLD, 3)
			lock_box.add_child(lock_lbl)

		var name_col: Color = Color(0.95, 0.98, 1.0) if is_unlocked else Color(0.62, 0.68, 0.78)
		var nl := UiTheme.label(aname, 11, name_col, 3)
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(nl)

		UiTheme.ignore_mouse(tile)
		if is_unlocked:
			UiTheme.make_tap(tile, func():
				_sel_avatar = aid
				PlayerProfile.set_avatar_id(aid)
				_refresh_avatar_preview()
				_refresh_avatar_tiles()
				profile_updated.emit()
				_sync_profile_online()
			)
		else:
			UiTheme.make_tap(tile, func():
				if _save_status != null:
					_save_status.text = "🎁 %s terkunci (%s) — dapatkan dari Hadiah / Gift!" % [aname, gtag]
					_save_status.add_theme_color_override("font_color", UiTheme.COL_GOLD)
			)
		_avatar_tiles[aid] = {"tile": tile, "rcol": rcol, "unlocked": is_unlocked}

	if _tab_meta_lbl != null:
		var tlabel: String = String(AvatarCatalog.TABS[clampi(_active_tab, 0, AvatarCatalog.TABS.size() - 1)]["label"])
		if locked_in_tab > 0:
			_tab_meta_lbl.text = "%s · %d Terbuka · 🔒 %d Gift" % [tlabel, unlocked_in_tab, locked_in_tab]
		else:
			_tab_meta_lbl.text = "%s · %d Terbuka Gratis" % [tlabel, unlocked_in_tab]

	_refresh_avatar_tiles()

func _refresh_avatar_tiles() -> void:
	for aid in _avatar_tiles.keys():
		var info: Dictionary = _avatar_tiles[aid]
		var tile: PanelContainer = info["tile"]
		var rcol: Color = info["rcol"]
		var is_unlocked: bool = bool(info.get("unlocked", true))
		var sel: bool = (String(aid) == _sel_avatar)
		var border: Color = UiTheme.COL_GOLD if sel else (Color(rcol.r, rcol.g, rcol.b, 0.58) if is_unlocked else Color(0.55, 0.44, 0.16, 0.55))
		var bg: Color = Color(0.12, 0.24, 0.44, 0.98) if sel else (Color(0.05, 0.10, 0.22, 0.92) if is_unlocked else Color(0.04, 0.06, 0.13, 0.88))
		tile.add_theme_stylebox_override("panel", _neon_panel(bg, 14, border, 4 if sel else 2, 4))

func _refresh_frame_btns() -> void:
	for fid in _frame_btns.keys():
		var info: Dictionary = _frame_btns[fid]
		var b: Button = info["btn"]
		var col: Color = info["col"]
		var sel: bool = (String(fid) == _sel_frame)
		UiTheme.style_segment(b, sel, col)

func _refresh_tab_btns() -> void:
	for ti in _tab_btns.keys():
		var b: Button = _tab_btns[ti]
		var col: Color = AvatarCatalog.TABS[int(ti)]["col"]
		UiTheme.style_segment(b, int(ti) == _active_tab, col)

func _refresh_avatar_preview() -> void:
	if _avatar_tex == null:
		return
	_avatar_tex.texture = AvatarCatalog.load_avatar(_sel_avatar)
	var fcol: Color = AvatarCatalog.frame_color(_sel_frame)
	_avatar_ring.add_theme_stylebox_override("panel", _neon_panel(Color(0.06, 0.14, 0.30), 63, fcol, 5, 0))
	var av_info: Dictionary = AvatarCatalog.get_info(_sel_avatar)
	_avatar_title_lbl.text = String(av_info["name"])
	var rar: String = String(av_info["rarity"])
	var rcol: Color = AvatarCatalog.rarity_color(rar)
	_avatar_rarity_pill.text = rar
	var rsb := UiTheme.comic_box(rcol.darkened(0.20), 12, UiTheme.COL_OUTLINE, 2, 4)
	rsb.content_margin_left = 10; rsb.content_margin_right = 10
	rsb.content_margin_top = 3; rsb.content_margin_bottom = 3
	_avatar_rarity_pill.add_theme_stylebox_override("normal", rsb)
	if _unlock_pill != null:
		_unlock_pill.text = "%d/%d TERBUKA" % [PlayerProfile.unlocked_avatar_count(), AvatarCatalog.AVATARS.size()]

func _make_stat_card(title_txt: String, val_txt: String, col: Color) -> Dictionary:
	var pn := PanelContainer.new()
	pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pn.add_theme_stylebox_override("panel", _neon_panel(Color(0.06, 0.13, 0.26, 0.95), 14, Color(col.r, col.g, col.b, 0.60), 2, 7))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pn.add_child(v)
	v.add_child(UiTheme.label(title_txt, 11, UiTheme.COL_MUTED, 3))
	var vl := UiTheme.label(val_txt, 17, col, 5)
	v.add_child(vl)
	return {"panel": pn, "val": vl}

func _on_reroll_profile() -> void:
	var loc_name: String = PlayerProfile.roll_local_nickname()
	var loc_av: String = PlayerProfile.roll_random_avatar_id()
	var loc_fr: String = PlayerProfile.roll_random_frame_id()
	PlayerProfile.apply_bootstrapped_profile(loc_name, loc_av, loc_fr, false)
	_sel_avatar = PlayerProfile.avatar_id()
	_sel_frame = PlayerProfile.frame_id()
	_active_tab = AvatarCatalog.find_tab_index(_sel_avatar)
	var pn: String = PlayerProfile.player_name()
	if _name_input != null:
		_name_input.text = pn
	if _name_display != null:
		_name_display.text = pn
	_refresh_avatar_preview()
	_refresh_frame_btns()
	_refresh_tab_btns()
	_rebuild_avatar_grid()
	profile_updated.emit()

	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("bootstrap_profile"):
		if _save_status != null:
			_save_status.text = "🎲 Mengacak gamertag unik dari server..."
			_save_status.add_theme_color_override("font_color", NEON)
		rc.bootstrap_profile(true)
	elif _save_status != null:
		_save_status.text = "✓ Profil acak lokal siap: %s" % pn
		_save_status.add_theme_color_override("font_color", UiTheme.COL_GOLD)

func _on_server_profile_bootstrapped(ok: bool, _pl: Dictionary) -> void:
	_sel_avatar = PlayerProfile.avatar_id()
	_sel_frame = PlayerProfile.frame_id()
	_active_tab = AvatarCatalog.find_tab_index(_sel_avatar)
	var pn: String = PlayerProfile.player_name()
	if _name_input != null:
		_name_input.text = pn
	if _name_display != null:
		_name_display.text = pn
	_refresh_avatar_preview()
	_refresh_frame_btns()
	_refresh_tab_btns()
	_rebuild_avatar_grid()
	profile_updated.emit()
	if _save_status != null:
		if ok:
			_save_status.text = "✓ Profil acak unik: %s" % pn
			_save_status.add_theme_color_override("font_color", UiTheme.COL_GREEN)
		else:
			_save_status.text = "✓ Profil acak lokal siap (offline)"
			_save_status.add_theme_color_override("font_color", UiTheme.COL_GOLD)

func _on_save_name() -> void:
	if _name_input == null:
		return
	var raw: String = _name_input.text.strip_edges()
	PlayerProfile.set_player_name(raw)
	var saved: String = PlayerProfile.player_name()
	_name_input.text = saved
	_name_display.text = saved
	_save_status.text = "✓ Disimpan: %s" % saved
	_save_status.add_theme_color_override("font_color", UiTheme.COL_GREEN)
	profile_updated.emit()
	_sync_profile_online()

func _refresh_colors() -> void:
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == _color_idx, nm)

func refresh(color_idx: int) -> void:
	_color_idx = color_idx
	_sel_avatar = PlayerProfile.avatar_id()
	_sel_frame = PlayerProfile.frame_id()
	_active_tab = AvatarCatalog.find_tab_index(_sel_avatar)
	if _name_display == null:
		return
	var pn: String = PlayerProfile.player_name()
	_name_display.text = pn
	_name_input.text = pn
	_rank_pill.text = "★ LV.%d · %s" % [PlayerProfile.level(), PlayerProfile.rank_title().to_upper()]
	_coins_lbl.text = PlayerWallet.fmt(PlayerWallet.coins())
	_gems_lbl.text = PlayerWallet.fmt(PlayerWallet.gems())
	var prog: Dictionary = SurvivalLobby.load_progress()
	_wave_lbl.text = "W%d" % int(prog.get("best_wave", 0))
	_trophy_lbl.text = "🏆 %d" % int(prog.get("cup_trophies", 0))
	_save_status.text = "Avatar & nama otomatis tersimpan lokal"
	_save_status.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	_refresh_avatar_preview()
	_refresh_frame_btns()
	_refresh_tab_btns()
	_rebuild_avatar_grid()
	_refresh_colors()
