extends VBoxContainer
# ProfilePage.gd — Halaman Profil Pemain penuh layar bergaya Cyberpunk Esports.
# Bisa dibuka dari chip profil pojok kiri atas di Beranda: edit nama (tersimpan ke user://profile.cfg),
# pilih warna tim favorit, lihat saldo Koin/Permata, dan statistik bermain.

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const PlayerWallet = preload("res://scripts/PlayerWallet.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")

const NEON: Color = Color(0.18, 0.88, 1.0)

signal back_requested
signal profile_updated
signal color_selected(color_idx: int)

var _color_idx: int = 0
var _avatar: UiTheme.BuddyPortrait
var _name_display: Label
var _rank_pill: Label
var _name_input: LineEdit
var _save_status: Label
var _coins_lbl: Label
var _gems_lbl: Label
var _wave_lbl: Label
var _score_lbl: Label
var _trophy_lbl: Label
var _surv_rank_pill: Label
var _swatches: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	refresh(_color_idx)

func _neon_panel(bg: Color, radius: int, border: Color, bw: int = 2, pad: int = 14) -> StyleBoxFlat:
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

	var back := UiTheme.btn("◀ Kembali", Color(0.24, 0.30, 0.46), 17, Vector2(142, 48))
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)

	var title := UiTheme.label("PROFIL PEMAIN", 32, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	_rank_pill = UiTheme.pill("★ LV.12 · ROOKIE PLAYER", Color(0.08, 0.22, 0.44), UiTheme.COL_GOLD)
	head.add_child(_rank_pill)

	# 2. Body 2 Kolom Full-Height
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# ---------------- KIRI: Avatar + Edit Nama ----------------
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.95
	left.add_theme_stylebox_override("panel", _neon_panel(Color(0.04, 0.09, 0.20, 0.94), 22, Color(NEON.r, NEON.g, NEON.b, 0.78), 3, 18))
	body.add_child(left)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)

	_name_display = UiTheme.label(PlayerProfile.player_name(), 28, Color(1, 1, 1), 7)
	lv.add_child(_name_display)

	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 8)
	lv.add_child(sub_row)
	sub_row.add_child(UiTheme.pill("LOCAL PROFILE", Color(0.08, 0.34, 0.44), Color(0.86, 0.98, 1.0)))
	sub_row.add_child(UiTheme.pill("SIAP MABAR", UiTheme.COL_GREEN, Color(1, 1, 1)))

	_avatar = UiTheme.BuddyPortrait.new(172, 190, true, false)
	_avatar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_avatar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(_avatar)

	# Kotak Edit Nama Pemain
	var edit_box := PanelContainer.new()
	edit_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_box.add_theme_stylebox_override("panel", _neon_panel(Color(0.06, 0.13, 0.26, 0.95), 18, Color(NEON.r, NEON.g, NEON.b, 0.65), 2, 12))
	lv.add_child(edit_box)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 8)
	edit_box.add_child(ev)
	ev.add_child(UiTheme.label("UBAH NAMA PEMAIN (MAKS %d KARAKTER)" % PlayerProfile.MAX_NAME, 14, UiTheme.COL_GOLD, 4))

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 10)
	ev.add_child(input_row)

	_name_input = LineEdit.new()
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0, 52)
	_name_input.max_length = PlayerProfile.MAX_NAME
	_name_input.placeholder_text = "Ketik nama kamu..."
	_name_input.text = PlayerProfile.player_name()
	_name_input.add_theme_font_size_override("font_size", 20)
	_name_input.add_theme_color_override("font_color", Color(1, 1, 1))
	_name_input.add_theme_color_override("font_placeholder_color", Color(0.55, 0.68, 0.84))
	var in_sb := _neon_panel(Color(0.03, 0.07, 0.16, 0.98), 14, NEON, 2, 10)
	var in_foc := _neon_panel(Color(0.05, 0.11, 0.24, 0.98), 14, UiTheme.COL_GOLD, 3, 10)
	_name_input.add_theme_stylebox_override("normal", in_sb)
	_name_input.add_theme_stylebox_override("focus", in_foc)
	_name_input.text_submitted.connect(func(_t: String): _on_save_name())
	input_row.add_child(_name_input)

	var save_btn := UiTheme.btn("SIMPAN", UiTheme.COL_GREEN, 19, Vector2(128, 52))
	save_btn.pressed.connect(_on_save_name)
	input_row.add_child(save_btn)

	_save_status = UiTheme.label("Nama ini tampil di Beranda & ruang Mabar", 12, UiTheme.COL_MUTED)
	ev.add_child(_save_status)

	# ---------------- KANAN: Dompet + Statistik + Warna Tim ----------------
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.05
	right.add_theme_stylebox_override("panel", _neon_panel(Color(0.04, 0.09, 0.20, 0.94), 22, Color(NEON.r, NEON.g, NEON.b, 0.78), 3, 18))
	body.add_child(right)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 14)
	right.add_child(rv)

	# Dompet Pemain
	rv.add_child(UiTheme.label("DOMPET & ASET", 17, UiTheme.COL_GOLD, 5))
	var wal_row := HBoxContainer.new()
	wal_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wal_row.add_theme_constant_override("separation", 12)
	rv.add_child(wal_row)

	var coin_card := _make_stat_card("KOIN EMAS", "125.000", Color(1.0, 0.80, 0.16))
	_coins_lbl = coin_card["val"]
	wal_row.add_child(coin_card["panel"])

	var gem_card := _make_stat_card("PERMATA", "2.500", Color(0.24, 0.90, 1.0))
	_gems_lbl = gem_card["val"]
	wal_row.add_child(gem_card["panel"])

	# Statistik & Prestasi
	var stat_hdr := HBoxContainer.new()
	stat_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	stat_hdr.add_theme_constant_override("separation", 10)
	rv.add_child(stat_hdr)
	stat_hdr.add_child(UiTheme.label("STATISTIK & PRESTASI", 17, UiTheme.COL_GOLD, 5))
	_surv_rank_pill = UiTheme.pill("BRONZE", Color(0.82, 0.48, 0.24), Color(1, 1, 1))
	stat_hdr.add_child(_surv_rank_pill)

	var stat_row := HBoxContainer.new()
	stat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_row.add_theme_constant_override("separation", 10)
	rv.add_child(stat_row)

	var c_wave := _make_stat_card("BEST WAVE", "0", Color(0.22, 0.92, 0.56))
	_wave_lbl = c_wave["val"]
	stat_row.add_child(c_wave["panel"])

	var c_score := _make_stat_card("BEST SKOR", "0", Color(0.32, 0.86, 1.0))
	_score_lbl = c_score["val"]
	stat_row.add_child(c_score["panel"])

	var c_trophy := _make_stat_card("PIALA CUP", "0", UiTheme.COL_GOLD)
	_trophy_lbl = c_trophy["val"]
	stat_row.add_child(c_trophy["panel"])

	# Warna Tim Favorit
	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", _neon_panel(Color(0.06, 0.13, 0.26, 0.95), 18, Color(NEON.r, NEON.g, NEON.b, 0.60), 2, 12))
	rv.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("WARNA TIM FAVORIT", 15, UiTheme.COL_GOLD, 5))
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
			_color_idx = idx_cap
			_refresh_colors()
			color_selected.emit(idx_cap)
		)
		color_bar.add_child(sw)
		_swatches[i] = sw

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(grow)

	var done_btn := UiTheme.btn("SELESAI & KEMBALI ▶", UiTheme.COL_GREEN, 24, Vector2(0, 68))
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.pressed.connect(func():
		_on_save_name()
		back_requested.emit()
	)
	rv.add_child(done_btn)

func _make_stat_card(title_txt: String, val_txt: String, col: Color) -> Dictionary:
	var pn := PanelContainer.new()
	pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pn.add_theme_stylebox_override("panel", _neon_panel(Color(0.06, 0.13, 0.26, 0.95), 16, Color(col.r, col.g, col.b, 0.65), 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pn.add_child(v)
	v.add_child(UiTheme.label(title_txt, 12, UiTheme.COL_MUTED, 3))
	var vl := UiTheme.label(val_txt, 24, col, 6)
	v.add_child(vl)
	return {"panel": pn, "val": vl}

func _on_save_name() -> void:
	if _name_input == null:
		return
	var raw: String = _name_input.text.strip_edges()
	PlayerProfile.set_player_name(raw)
	var saved: String = PlayerProfile.player_name()
	_name_input.text = saved
	_name_display.text = saved
	_save_status.text = "✓ Nama disimpan sebagai: %s" % saved
	_save_status.add_theme_color_override("font_color", UiTheme.COL_GREEN)
	profile_updated.emit()

func _refresh_colors() -> void:
	if _avatar != null:
		_avatar.set_team_color_idx(_color_idx)
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == _color_idx, nm)

func refresh(color_idx: int) -> void:
	_color_idx = color_idx
	if _name_display == null:
		return
	var pn: String = PlayerProfile.player_name()
	_name_display.text = pn
	_name_input.text = pn
	_rank_pill.text = "★ LV.%d · %s" % [PlayerProfile.level(), PlayerProfile.rank_title().to_upper()]
	_coins_lbl.text = PlayerWallet.fmt(PlayerWallet.coins())
	_gems_lbl.text = PlayerWallet.fmt(PlayerWallet.gems())
	var prog: Dictionary = SurvivalLobby.load_progress()
	var bw: int = int(prog.get("best_wave", 0))
	var bs: int = int(prog.get("best_score", 0))
	var tr: int = int(prog.get("cup_trophies", 0))
	_wave_lbl.text = "Wave %d" % bw
	_score_lbl.text = PlayerWallet.fmt(bs)
	_trophy_lbl.text = "🏆 %d" % tr
	var rk: Dictionary = SurvivalLobby.rank_for_wave(bw)
	_surv_rank_pill.text = String(rk["name"])
	var rsb := UiTheme.comic_box(rk["col"], 14, UiTheme.COL_OUTLINE, 3, 4)
	rsb.content_margin_left = 12; rsb.content_margin_right = 12
	rsb.content_margin_top = 5; rsb.content_margin_bottom = 5
	_surv_rank_pill.add_theme_stylebox_override("normal", rsb)
	_save_status.text = "Nama ini tampil di Beranda & ruang Mabar"
	_save_status.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	_refresh_colors()
