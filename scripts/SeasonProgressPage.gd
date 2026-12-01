extends VBoxContainer
# SeasonProgressPage.gd — Halaman Progres Season & Rank 2-kolom ala CODM / Mobile Legends:
# Kiri: Kartu Hero Pangkat aktif + BuddyPortrait animasi + Statistik Musim 2x2.
# Kanan: Tangga 7 Rank interaktif (bisa diklik) + 3 Kartu Divisi Sub-Rank (C -> B -> A) berdampingan.

const UiTheme = preload("res://scripts/UiTheme.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)

signal back_requested

var _season_pill: Label = null
var _vp_pill: Label = null
var _portrait: UiTheme.BuddyPortrait = null
var _hero_tier_lbl: Label = null
var _hero_rp_lbl: Label = null
var _hero_bar: ProgressBar = null
var _next_lbl: Label = null
var _stat_wins: Label = null
var _stat_matches: Label = null
var _stat_wr: Label = null
var _stat_streak: Label = null
var _ladder_row: HBoxContainer = null
var _sub_hdr: Label = null
var _sub_row: HBoxContainer = null
var _countdown_timer: Timer = null

var _selected_major_idx: int = -1
var _cached_rp: int = 100
var _cached_tier: String = "Rookie C"

const MAJOR_TIERS: Array = [
	{"key": "Rookie", "title": "ROOKIE", "ico": "🌱", "col": Color(0.76, 0.52, 0.32), "sub_mins": [0, 25, 60], "cap": 120},
	{"key": "Veteran", "title": "VETERAN", "ico": "🛡️", "col": Color(0.68, 0.78, 0.88), "sub_mins": [120, 200, 300], "cap": 420},
	{"key": "Elite", "title": "ELITE", "ico": "🔥", "col": Color(0.98, 0.76, 0.22), "sub_mins": [420, 560, 700], "cap": 850},
	{"key": "Pro", "title": "PRO", "ico": "💎", "col": Color(0.20, 0.88, 0.94), "sub_mins": [850, 1000, 1150], "cap": 1300},
	{"key": "Master", "title": "MASTER", "ico": "⚔️", "col": Color(0.68, 0.42, 0.98), "sub_mins": [1300, 1450, 1600], "cap": 1750},
	{"key": "Grand Master", "title": "G. MASTER", "ico": "🔱", "col": Color(1.0, 0.60, 0.14), "sub_mins": [1750, 1900, 2050], "cap": 2200},
	{"key": "Legendary", "title": "LEGENDARY", "ico": "👑", "col": Color(1.0, 0.28, 0.38), "sub_mins": [2200], "cap": 2200},
]

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_connect_client()
	_build_ui()
	refresh()

func _connect_client() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_signal("leaderboard_loaded") and not rc.leaderboard_loaded.is_connected(_on_synced):
		rc.leaderboard_loaded.connect(_on_synced)

func _on_synced(_ok: bool, _data: Dictionary) -> void:
	_render_state(false)

func _panel_sb(bg: Color, border: Color, pad: int = 12, radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(pad)
	return sb

func _make_stat_tile(icon_txt: String, title_txt: String, accent: Color) -> Dictionary:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.11, 0.24, 0.92), Color(accent.r, accent.g, accent.b, 0.45), 7, 12))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	tile.add_child(vb)
	var k_l := UiTheme.label("%s %s" % [icon_txt, title_txt], 11, Color(0.72, 0.84, 0.98), 2)
	vb.add_child(k_l)
	var v_l := UiTheme.label("0", 16, accent, 3)
	vb.add_child(v_l)
	return {"panel": tile, "val": v_l}

func _build_ui() -> void:
	# 1. Header Bar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	add_child(head)

	var back_b := UiTheme.btn("◀ Kembali", Color(0.22, 0.30, 0.46), 15, Vector2(130, 42))
	back_b.pressed.connect(func(): back_requested.emit())
	head.add_child(back_b)

	var title_l := UiTheme.label("🏆 ROAD TO LEGENDARY", 24, GOLD, 6)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)

	_season_pill = UiTheme.pill("⏳ S1-2026", Color(0.07, 0.16, 0.34), Color(0.76, 0.95, 1.0))
	head.add_child(_season_pill)

	_vp_pill = UiTheme.pill("🏆 0 VP", Color(0.24, 0.15, 0.04), GOLD)
	head.add_child(_vp_pill)

	var sync_b := UiTheme.btn("🔄 SYNC", Color(0.10, 0.50, 0.84), 14, Vector2(106, 42))
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_leaderboard"):
				rc.fetch_leaderboard(25)
	)
	head.add_child(sync_b)

	_countdown_timer = Timer.new()
	_countdown_timer.wait_time = 30.0
	_countdown_timer.autostart = true
	_countdown_timer.timeout.connect(_update_season_pill)
	add_child(_countdown_timer)

	# 2. Main 2-Column Body
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	# --- Kolom Kiri: Kartu Hero Pangkat Saat Ini ---
	var hero_card := PanelContainer.new()
	hero_card.custom_minimum_size = Vector2(308, 0)
	hero_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.08, 0.19, 0.96), Color(NEON.r, NEON.g, NEON.b, 0.78), 14, 18))
	body.add_child(hero_card)

	var hero_vb := VBoxContainer.new()
	hero_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_vb.add_theme_constant_override("separation", 8)
	hero_card.add_child(hero_vb)

	var hero_tag := UiTheme.label("PANGKAT MUSIM AKTIF", 12, NEON, 3)
	hero_vb.add_child(hero_tag)

	var port_wrap := CenterContainer.new()
	port_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_vb.add_child(port_wrap)
	_portrait = UiTheme.BuddyPortrait.new(112, 130, true)
	port_wrap.add_child(_portrait)

	_hero_tier_lbl = UiTheme.label("🌱 ROOKIE C", 22, GOLD, 5)
	hero_vb.add_child(_hero_tier_lbl)

	_hero_rp_lbl = UiTheme.label("100 RP  ·  LV.1", 14, Color(0.95, 0.98, 1.0), 3)
	hero_vb.add_child(_hero_rp_lbl)

	_hero_bar = ProgressBar.new()
	_hero_bar.min_value = 0.0
	_hero_bar.max_value = 100.0
	_hero_bar.value = 0.0
	_hero_bar.show_percentage = false
	_hero_bar.custom_minimum_size = Vector2(0, 14)
	var hbg := StyleBoxFlat.new()
	hbg.bg_color = Color(0.05, 0.12, 0.25, 0.96)
	hbg.set_corner_radius_all(7)
	var hfill := StyleBoxFlat.new()
	hfill.bg_color = Color(0.18, 0.92, 0.60, 0.98)
	hfill.set_corner_radius_all(7)
	_hero_bar.add_theme_stylebox_override("background", hbg)
	_hero_bar.add_theme_stylebox_override("fill", hfill)
	hero_vb.add_child(_hero_bar)

	_next_lbl = UiTheme.label("Target berikutnya: ...", 12, Color(0.36, 0.96, 0.72), 2)
	_next_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_vb.add_child(_next_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_vb.add_child(spacer)

	var stat_grid := GridContainer.new()
	stat_grid.columns = 2
	stat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_grid.add_theme_constant_override("h_separation", 8)
	stat_grid.add_theme_constant_override("v_separation", 8)
	hero_vb.add_child(stat_grid)

	var t_wins: Dictionary = _make_stat_tile("🏅", "MENANG", Color(0.30, 0.96, 0.64))
	var t_matches: Dictionary = _make_stat_tile("🎮", "MATCH", NEON)
	var t_wr: Dictionary = _make_stat_tile("📊", "WINRATE", GOLD)
	var t_streak: Dictionary = _make_stat_tile("🔥", "STREAK", Color(1.0, 0.56, 0.22))
	_stat_wins = t_wins["val"] as Label
	_stat_matches = t_matches["val"] as Label
	_stat_wr = t_wr["val"] as Label
	_stat_streak = t_streak["val"] as Label
	stat_grid.add_child(t_wins["panel"] as Control)
	stat_grid.add_child(t_matches["panel"] as Control)
	stat_grid.add_child(t_wr["panel"] as Control)
	stat_grid.add_child(t_streak["panel"] as Control)

	# --- Kolom Kanan: Tangga 7 Rank Interaktif + Kartu Sub-Rank C/B/A ---
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 10)
	body.add_child(right_vb)

	# Atas: Tangga 7 Rank Utama (proporsional penuh lebar, tanpa scroll gantung)
	var track_card := PanelContainer.new()
	track_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.96), Color(0.26, 0.52, 0.88, 0.78), 12, 16))
	right_vb.add_child(track_card)

	var track_vb := VBoxContainer.new()
	track_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_vb.add_theme_constant_override("separation", 8)
	track_card.add_child(track_vb)

	var track_top := HBoxContainer.new()
	track_top.add_theme_constant_override("separation", 8)
	track_vb.add_child(track_top)

	var track_title := UiTheme.label("JALUR 7 RANK UTAMA", 14, GOLD, 3)
	track_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	track_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_top.add_child(track_title)

	var track_hint := UiTheme.label("Ketuk rank untuk melihat divisi C · B · A", 11, Color(0.68, 0.86, 1.0), 2)
	track_top.add_child(track_hint)

	_ladder_row = HBoxContainer.new()
	_ladder_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ladder_row.custom_minimum_size = Vector2(0, 168)
	_ladder_row.alignment = BoxContainer.ALIGNMENT_END
	_ladder_row.add_theme_constant_override("separation", 6)
	track_vb.add_child(_ladder_row)

	# Bawah: Kartu Divisi Sub-Rank C -> B -> A Berdampingan
	var sub_card := PanelContainer.new()
	sub_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.96), Color(0.24, 0.46, 0.78, 0.68), 12, 16))
	right_vb.add_child(sub_card)

	var sub_vb := VBoxContainer.new()
	sub_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_vb.add_theme_constant_override("separation", 10)
	sub_card.add_child(sub_vb)

	_sub_hdr = UiTheme.label("DIVISI SUB-RANK", 14, GOLD, 3)
	_sub_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub_vb.add_child(_sub_hdr)

	_sub_row = HBoxContainer.new()
	_sub_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sub_row.add_theme_constant_override("separation", 10)
	sub_vb.add_child(_sub_row)

func _major_index_for_rp(rp: int) -> int:
	var idx: int = 0
	for i in range(MAJOR_TIERS.size()):
		var t: Dictionary = MAJOR_TIERS[i]
		var subs: Array = t["sub_mins"]
		if rp >= int(subs[0]):
			idx = i
	return idx

func _update_season_pill() -> void:
	if _season_pill == null:
		return
	var rc: Node = get_node_or_null("/root/RankingClient")
	var season_s: String = String(rc.active_season) if (rc != null and "active_season" in rc and String(rc.active_season) != "") else "S1-2026"
	var rem_t: String = String(rc.season_remaining_text()) if (rc != null and rc.has_method("season_remaining_text")) else ""
	_season_pill.text = ("⏳ %s · %s" % [season_s, rem_t]) if rem_t != "" else ("⏳ %s" % season_s)

func refresh() -> void:
	_connect_client()
	_render_state(true)

func refresh_all() -> void:
	refresh()

func _select_major(idx: int) -> void:
	_selected_major_idx = clampi(idx, 0, MAJOR_TIERS.size() - 1)
	_render_ladder_and_subs()

func _render_state(reset_selection: bool) -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	var rp: int = 100
	var xp: int = 0
	var vp: int = 0
	var wins: int = 0
	var matches: int = 0
	var b_streak: int = 0
	var col_idx: int = 0
	var tier_s: String = "Rookie C"
	var lv_n: int = 1
	if rc != null:
		if "rank_points" in rc:
			rp = int(rc.rank_points)
		if "local_xp" in rc:
			xp = int(rc.local_xp)
		if "vp_total" in rc:
			vp = int(rc.vp_total)
		if "local_wins" in rc:
			wins = int(rc.local_wins)
		if "local_matches" in rc:
			matches = int(rc.local_matches)
		if "best_streak" in rc:
			b_streak = int(rc.best_streak)
		if "avatar_color" in rc:
			col_idx = int(rc.avatar_color)
		if "tier" in rc and String(rc.tier) != "":
			tier_s = String(rc.tier)
		if rc.has_method("get_player_level"):
			lv_n = int(rc.get_player_level())

	_cached_rp = rp
	_cached_tier = tier_s
	var cur_major_idx: int = _major_index_for_rp(rp)
	if reset_selection or _selected_major_idx < 0:
		_selected_major_idx = cur_major_idx

	_update_season_pill()
	if _vp_pill != null:
		_vp_pill.text = "🏆 %d VP" % vp
	if _portrait != null:
		_portrait.set_team_color_idx(col_idx)

	var cur_td: Dictionary = MAJOR_TIERS[cur_major_idx]
	var cur_col: Color = cur_td["col"]
	var badge_s: String = str(rc.tier_badge(tier_s)) if (rc != null and rc.has_method("tier_badge")) else String(cur_td["ico"])
	if _hero_tier_lbl != null:
		_hero_tier_lbl.text = "%s %s" % [badge_s, tier_s.to_upper()]
		_hero_tier_lbl.add_theme_color_override("font_color", cur_col.lightened(0.22))
	if _hero_rp_lbl != null:
		_hero_rp_lbl.text = "%d RP  ·  LV.%d  (%d XP)" % [rp, lv_n, xp]

	var ratio_val: float = 1.0
	var next_txt: String = "👑 PUNCAK LEGENDARY TERCAPAI!"
	if rc != null and rc.has_method("next_tier_info"):
		var nti: Dictionary = rc.next_tier_info(rp)
		ratio_val = float(nti.get("ratio", 0.0))
		if not bool(nti.get("is_max", false)):
			var nt: String = String(nti.get("next_tier", ""))
			var rem: int = int(nti.get("remaining_rp", 0))
			var nb: String = str(rc.tier_badge(nt)) + " " if rc.has_method("tier_badge") else ""
			next_txt = "Target: +%d RP lagi ke %s%s" % [rem, nb, nt]

	if _hero_bar != null:
		_hero_bar.value = clampf(ratio_val * 100.0, 0.0, 100.0)
	if _next_lbl != null:
		_next_lbl.text = next_txt

	var wr_pct: int = int(round(float(wins) * 100.0 / float(maxi(1, matches)))) if matches > 0 else 0
	if _stat_wins != null:
		_stat_wins.text = str(wins)
	if _stat_matches != null:
		_stat_matches.text = str(matches)
	if _stat_wr != null:
		_stat_wr.text = "%d%%" % wr_pct
	if _stat_streak != null:
		_stat_streak.text = "x%d" % b_streak

	_render_ladder_and_subs()

func _render_ladder_and_subs() -> void:
	var rp: int = _cached_rp
	var tier_s: String = _cached_tier
	var cur_major_idx: int = _major_index_for_rp(rp)
	var sel_idx: int = clampi(_selected_major_idx, 0, MAJOR_TIERS.size() - 1)

	# 1. Tangga 7 Rank Utama
	if _ladder_row != null:
		for ch in _ladder_row.get_children():
			ch.queue_free()
		for i in range(MAJOR_TIERS.size()):
			var td: Dictionary = MAJOR_TIERS[i]
			var subs: Array = td["sub_mins"]
			var base_rp: int = int(subs[0])
			var is_cur: bool = (i == cur_major_idx)
			var is_sel: bool = (i == sel_idx)
			var is_next: bool = (i == cur_major_idx + 1)
			var unlocked: bool = rp >= base_rp
			var t_col: Color = td["col"]

			var step_wrap := VBoxContainer.new()
			step_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			step_wrap.alignment = BoxContainer.ALIGNMENT_END
			step_wrap.add_theme_constant_override("separation", 4)
			_ladder_row.add_child(step_wrap)

			var marker_txt: String = "★ POSISI" if is_cur else ("▲ TUJUAN" if is_next else ("✓ LULUS" if unlocked else "%d RP" % base_rp))
			var marker_col: Color = GOLD if is_cur else (Color(0.32, 0.96, 0.68) if is_next else (Color(0.56, 0.88, 0.72) if unlocked else Color(0.56, 0.66, 0.82)))
			step_wrap.add_child(UiTheme.label(marker_txt, 10, marker_col, 2))

			var box := PanelContainer.new()
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var step_h: int = 66 + i * 11
			box.custom_minimum_size = Vector2(0, step_h)
			var bg_c: Color = Color(t_col.r * 0.34, t_col.g * 0.34, t_col.b * 0.44, 0.98) if is_sel else (Color(t_col.r * 0.24, t_col.g * 0.24, t_col.b * 0.34, 0.95) if (is_cur or unlocked) else Color(0.05, 0.09, 0.19, 0.88))
			var bd_c: Color = GOLD if is_cur else (NEON if is_sel else (Color(0.32, 0.96, 0.68) if is_next else (t_col if unlocked else Color(0.28, 0.38, 0.54, 0.55))))
			var sb := _panel_sb(bg_c, bd_c, 6, 12)
			if is_sel or is_cur:
				sb.set_border_width_all(3)
				sb.shadow_color = Color(bd_c.r, bd_c.g, bd_c.b, 0.45)
				sb.shadow_size = 10
			box.add_theme_stylebox_override("panel", sb)
			step_wrap.add_child(box)

			var ivb := VBoxContainer.new()
			ivb.alignment = BoxContainer.ALIGNMENT_CENTER
			ivb.add_theme_constant_override("separation", 2)
			box.add_child(ivb)

			ivb.add_child(UiTheme.label(String(td["ico"]), 20, Color(1, 1, 1), 2))
			ivb.add_child(UiTheme.label(String(td["title"]), 11, GOLD if (is_cur or is_sel) else Color(1, 1, 1), 3))
			ivb.add_child(UiTheme.label("%d+" % base_rp, 10, Color(0.76, 0.88, 1.0), 2))

			UiTheme.ignore_mouse(box)
			var cap_i: int = i
			UiTheme.make_tap(box, func(): _select_major(cap_i))

	# 2. Kartu Divisi Sub-Rank (C -> B -> A) Berdampingan
	var sel_td: Dictionary = MAJOR_TIERS[sel_idx]
	var sel_subs: Array = sel_td["sub_mins"]
	var sel_col: Color = sel_td["col"]
	var cap_rp: int = int(sel_td["cap"])

	if _sub_hdr != null:
		var range_txt: String = ("%d+ RP (PUNCAK)" % int(sel_subs[0])) if sel_subs.size() == 1 else ("%d – %d RP" % [int(sel_subs[0]), cap_rp - 1])
		_sub_hdr.text = "DIVISI %s %s  ·  %s" % [String(sel_td["ico"]), String(sel_td["key"]).to_upper(), range_txt]

	if _sub_row != null:
		for ch in _sub_row.get_children():
			ch.queue_free()
		var labels: Array = ["C", "B", "A"] if sel_subs.size() == 3 else ["PEAK"]
		var roms: Array = ["DIVISI III", "DIVISI II", "DIVISI I"] if sel_subs.size() == 3 else ["TAHTA TERTINGGI"]

		for s_i in range(sel_subs.size()):
			var req_rp: int = int(sel_subs[s_i])
			var next_rp: int = int(sel_subs[s_i + 1]) if (s_i + 1 < sel_subs.size()) else cap_rp
			var sub_label: String = ("%s %s" % [String(sel_td["key"]), String(labels[s_i])]) if sel_subs.size() == 3 else "Legendary"
			var is_exact: bool = (sub_label == tier_s)
			var done_sub: bool = rp >= req_rp

			var div_card := PanelContainer.new()
			div_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			div_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var d_bg: Color = Color(sel_col.r * 0.24, sel_col.g * 0.24, sel_col.b * 0.34, 0.96) if is_exact else (Color(0.05, 0.12, 0.25, 0.94) if done_sub else Color(0.04, 0.08, 0.18, 0.88))
			var d_bd: Color = GOLD if is_exact else (Color(0.24, 0.90, 0.58, 0.82) if done_sub else Color(0.24, 0.36, 0.56, 0.55))
			var d_sb := _panel_sb(d_bg, d_bd, 12, 14)
			if is_exact:
				d_sb.set_border_width_all(3)
			div_card.add_theme_stylebox_override("panel", d_sb)
			_sub_row.add_child(div_card)

			var dvb := VBoxContainer.new()
			dvb.alignment = BoxContainer.ALIGNMENT_CENTER
			dvb.add_theme_constant_override("separation", 6)
			div_card.add_child(dvb)

			dvb.add_child(UiTheme.label(String(roms[s_i]), 11, Color(0.68, 0.84, 1.0), 2))
			dvb.add_child(UiTheme.label(String(sel_td["ico"]), 26, Color(1, 1, 1), 2))
			dvb.add_child(UiTheme.label(sub_label.to_upper(), 16, GOLD if is_exact else Color(1, 1, 1), 4))
			dvb.add_child(UiTheme.label("Syarat: %d RP" % req_rp, 12, Color(0.78, 0.90, 1.0), 2))

			# Progress bar divisi
			var span: int = maxi(1, next_rp - req_rp)
			var div_pct: float = 100.0 if (rp >= next_rp and sel_subs.size() > 1) else (100.0 if (sel_subs.size() == 1 and rp >= req_rp) else clampf(float(rp - req_rp) * 100.0 / float(span), 0.0, 100.0))
			if rp < req_rp:
				div_pct = 0.0
			var pbar := ProgressBar.new()
			pbar.min_value = 0.0
			pbar.max_value = 100.0
			pbar.value = div_pct
			pbar.show_percentage = false
			pbar.custom_minimum_size = Vector2(0, 8)
			var pbg := StyleBoxFlat.new()
			pbg.bg_color = Color(0.03, 0.07, 0.16, 0.95)
			pbg.set_corner_radius_all(4)
			var pfill := StyleBoxFlat.new()
			pfill.bg_color = GOLD if is_exact else (Color(0.22, 0.92, 0.58) if done_sub else NEON)
			pfill.set_corner_radius_all(4)
			pbar.add_theme_stylebox_override("background", pbg)
			pbar.add_theme_stylebox_override("fill", pfill)
			dvb.add_child(pbar)

			var st_txt: String = "★ POSISI SAAT INI" if is_exact else ("✓ TERCAPAI" if done_sub else "🔒 Kurang +%d RP" % maxi(0, req_rp - rp))
			var st_bg: Color = Color(0.76, 0.50, 0.08) if is_exact else (Color(0.10, 0.48, 0.30) if done_sub else Color(0.12, 0.18, 0.32))
			var st_fg: Color = Color(1, 0.98, 0.88) if is_exact else (Color(0.84, 1.0, 0.90) if done_sub else Color(0.74, 0.86, 1.0))
			var st_pill := UiTheme.pill(st_txt, st_bg, st_fg)
			var p_center := CenterContainer.new()
			p_center.add_child(st_pill)
			dvb.add_child(p_center)
