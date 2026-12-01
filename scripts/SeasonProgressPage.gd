extends VBoxContainer
# SeasonProgressPage.gd — Halaman Rank & Road to Legendary 100% Futuristik Cyberpunk (satu DNA dengan Main Menu):
# - Header pita heksagon neon + tombol pelat berpendar
# - Kartu Hero Kiri: Emblem Rank kustom (1★ Rookie -> 7★ Legendary) beranimasi cincin radar + Statistik 2x2
# - Kanan Atas: Tangga 7 Rank interaktif dengan emblem PNG masing-masing + bintang 1★..7★
# - Kanan Bawah: 3 Kartu Divisi Sub-Rank (C -> B -> A) berdampingan dengan panel kaca neon bersiku HUD

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const CyberPageKit = preload("res://scripts/CyberPageKit.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)

signal back_requested

var _season_pill: Label = null
var _vp_pill: Label = null
var _hero_panel: CyberPageKit.CyberGlassPanel = null
var _hero_emblem: CyberPageKit.RankEmblemWidget = null
var _hero_stars_lbl: Label = null
var _hero_tier_lbl: Label = null
var _hero_rp_lbl: Label = null
var _hero_bar: ProgressBar = null
var _next_lbl: Label = null
var _stat_wins: Label = null
var _stat_matches: Label = null
var _stat_wr: Label = null
var _stat_streak: Label = null
var _ladder_row: HBoxContainer = null
var _sub_hdr_lbl: Label = null
var _sub_row: HBoxContainer = null
var _countdown_timer: Timer = null

var _selected_major_idx: int = -1
var _cached_rp: int = 100
var _cached_tier: String = "Rookie C"

const MAJOR_TIERS: Array = [
	{"key": "Rookie", "title": "ROOKIE", "stars": 1, "col": Color(0.86, 0.56, 0.30), "sub_mins": [0, 25, 60], "cap": 120},
	{"key": "Veteran", "title": "VETERAN", "stars": 2, "col": Color(0.68, 0.82, 0.96), "sub_mins": [120, 200, 300], "cap": 420},
	{"key": "Elite", "title": "ELITE", "stars": 3, "col": Color(1.0, 0.78, 0.22), "sub_mins": [420, 560, 700], "cap": 850},
	{"key": "Pro", "title": "PRO", "stars": 4, "col": Color(0.18, 0.90, 0.98), "sub_mins": [850, 1000, 1150], "cap": 1300},
	{"key": "Master", "title": "MASTER", "stars": 5, "col": Color(0.74, 0.42, 1.0), "sub_mins": [1300, 1450, 1600], "cap": 1750},
	{"key": "Grand Master", "title": "G. MASTER", "stars": 6, "col": Color(1.0, 0.54, 0.16), "sub_mins": [1750, 1900, 2050], "cap": 2200},
	{"key": "Legendary", "title": "LEGENDARY", "stars": 7, "col": Color(1.0, 0.28, 0.42), "sub_mins": [2200], "cap": 2200},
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

func _make_stat_tile(title_txt: String, accent: Color) -> Dictionary:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.09, 0.22, 0.80), 10, Color(accent.r, accent.g, accent.b, 0.55), 1, 0.22, 6))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	tile.add_child(vb)
	var k_l := UiTheme.label(title_txt, 10, Color(0.72, 0.86, 1.0), 2)
	vb.add_child(k_l)
	var v_l := UiTheme.label("0", 16, accent, 3)
	LobbyKit.slant(v_l)
	vb.add_child(v_l)
	return {"panel": tile, "val": v_l}

func _build_ui() -> void:
	# 1. Header Futuristik Pita Heksagon (seragam Main Menu & Sub-Lobi)
	_season_pill = LobbyKit.pill("S1-2026", Color(0.14, 0.54, 0.84), Color(0.84, 0.97, 1.0))
	_vp_pill = LobbyKit.pill("0 VP", Color(0.82, 0.52, 0.10), GOLD)
	var sync_b := LobbyKit.plate("SYNC", NEON, 14, Vector2(92, 44))
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_leaderboard"):
				rc.fetch_leaderboard(25)
	)
	var head := CyberPageKit.page_header(
		"ROAD TO LEGENDARY",
		"SEASON RANK LADDER · 1★ ROOKIE → 7★ LEGENDARY",
		GOLD,
		[_season_pill, _vp_pill, sync_b],
		func(): back_requested.emit()
	)
	add_child(head)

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

	# --- Kolom Kiri: Kartu Hero Pangkat Saat Ini (Emblem Bintang 1..7 + Cincin Radar) ---
	_hero_panel = CyberPageKit.CyberGlassPanel.new(NEON, 14, 16, 0.48, 0.78)
	_hero_panel.custom_minimum_size = Vector2(310, 0)
	_hero_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_hero_panel)

	var hero_vb := VBoxContainer.new()
	hero_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_vb.add_theme_constant_override("separation", 6)
	_hero_panel.add_child(hero_vb)

	hero_vb.add_child(CyberPageKit.sec_title("PANGKAT AKTIF", NEON))

	var emb_wrap := CenterContainer.new()
	emb_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_vb.add_child(emb_wrap)
	_hero_emblem = CyberPageKit.RankEmblemWidget.new(0, 140.0, true)
	emb_wrap.add_child(_hero_emblem)

	_hero_stars_lbl = UiTheme.label("★", 16, GOLD, 4)
	hero_vb.add_child(_hero_stars_lbl)

	_hero_tier_lbl = UiTheme.label("ROOKIE C", 24, GOLD, 6)
	LobbyKit.slant(_hero_tier_lbl)
	hero_vb.add_child(_hero_tier_lbl)

	_hero_rp_lbl = UiTheme.label("100 RP  ·  LV.1", 13, Color(0.92, 0.98, 1.0), 3)
	hero_vb.add_child(_hero_rp_lbl)

	_hero_bar = CyberPageKit.cyber_bar(14.0, Color(0.18, 0.92, 0.66))
	hero_vb.add_child(_hero_bar)

	_next_lbl = UiTheme.label("Target: memuat...", 12, Color(0.42, 0.98, 0.78), 2)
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

	var t_wins: Dictionary = _make_stat_tile("MENANG", Color(0.28, 0.96, 0.64))
	var t_matches: Dictionary = _make_stat_tile("MATCH", NEON)
	var t_wr: Dictionary = _make_stat_tile("WINRATE", GOLD)
	var t_streak: Dictionary = _make_stat_tile("BEST STREAK", Color(1.0, 0.56, 0.22))
	_stat_wins = t_wins["val"] as Label
	_stat_matches = t_matches["val"] as Label
	_stat_wr = t_wr["val"] as Label
	_stat_streak = t_streak["val"] as Label
	stat_grid.add_child(t_wins["panel"] as Control)
	stat_grid.add_child(t_matches["panel"] as Control)
	stat_grid.add_child(t_wr["panel"] as Control)
	stat_grid.add_child(t_streak["panel"] as Control)

	# --- Kolom Kanan: Tangga 7 Rank Interaktif + 3 Kartu Divisi C/B/A ---
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 10)
	body.add_child(right_vb)

	# Atas: Tangga 7 Rank Utama dengan Emblem 1★..7★
	var track_card := CyberPageKit.CyberGlassPanel.new(NEON, 12, 16, 0.36, 0.74)
	track_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_child(track_card)

	var track_vb := VBoxContainer.new()
	track_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_vb.add_theme_constant_override("separation", 6)
	track_card.add_child(track_vb)

	var hint_l := UiTheme.label("Ketuk emblem untuk melihat divisi C · B · A", 11, Color(0.72, 0.90, 1.0), 2)
	track_vb.add_child(CyberPageKit.sec_title("JALUR 7 EMBLEM RANK (1★ → 7★)", GOLD, hint_l))

	_ladder_row = HBoxContainer.new()
	_ladder_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ladder_row.custom_minimum_size = Vector2(0, 186)
	_ladder_row.alignment = BoxContainer.ALIGNMENT_END
	_ladder_row.add_theme_constant_override("separation", 6)
	track_vb.add_child(_ladder_row)

	# Bawah: Kartu Divisi Sub-Rank C -> B -> A Berdampingan
	var sub_card := CyberPageKit.CyberGlassPanel.new(GOLD, 12, 16, 0.32, 0.74)
	sub_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(sub_card)

	var sub_vb := VBoxContainer.new()
	sub_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_vb.add_theme_constant_override("separation", 10)
	sub_card.add_child(sub_vb)

	var sh := CyberPageKit.sec_title("DIVISI SUB-RANK", GOLD)
	for ch in sh.get_children():
		if ch is Label:
			_sub_hdr_lbl = ch as Label
	sub_vb.add_child(sh)

	_sub_row = HBoxContainer.new()
	_sub_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sub_row.add_theme_constant_override("separation", 10)
	sub_vb.add_child(_sub_row)

func _major_index_for_rp(rp: int) -> int:
	return CyberPageKit.major_index_for_rp(rp)

func _update_season_pill() -> void:
	if _season_pill == null:
		return
	var rc: Node = get_node_or_null("/root/RankingClient")
	var season_s: String = String(rc.active_season) if (rc != null and "active_season" in rc and String(rc.active_season) != "") else "S1-2026"
	var rem_t: String = String(rc.season_remaining_text()) if (rc != null and rc.has_method("season_remaining_text")) else ""
	_season_pill.text = ("%s · %s" % [season_s, rem_t]) if rem_t != "" else season_s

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
		_vp_pill.text = "%d VP" % vp

	var cur_td: Dictionary = MAJOR_TIERS[cur_major_idx]
	var cur_col: Color = cur_td["col"]
	if _hero_panel != null:
		_hero_panel.set_accent(cur_col, 14, 16, 0.55, 0.78, 2)
	if _hero_emblem != null:
		_hero_emblem.set_rank(cur_major_idx, false)
	if _hero_stars_lbl != null:
		_hero_stars_lbl.text = "%s  (%d BINTANG)" % [CyberPageKit.stars_text(cur_major_idx), cur_major_idx + 1]
	if _hero_tier_lbl != null:
		_hero_tier_lbl.text = tier_s.to_upper()
		_hero_tier_lbl.add_theme_color_override("font_color", cur_col.lightened(0.28))
	if _hero_rp_lbl != null:
		_hero_rp_lbl.text = "%d RP  ·  LV.%d  (%d XP)" % [rp, lv_n, xp]

	var ratio_val: float = 1.0
	var next_txt: String = "PUNCAK LEGENDARY 7★ TERCAPAI!"
	if rc != null and rc.has_method("next_tier_info"):
		var nti: Dictionary = rc.next_tier_info(rp)
		ratio_val = float(nti.get("ratio", 0.0))
		if not bool(nti.get("is_max", false)):
			var nt: String = String(nti.get("next_tier", ""))
			var rem: int = int(nti.get("remaining_rp", 0))
			next_txt = "Target: +%d RP lagi menuju %s" % [rem, nt.to_upper()]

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

	# 1. Tangga 7 Rank Utama (masing-masing ber-Emblem PNG 1★..7★)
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
			step_wrap.add_theme_constant_override("separation", 3)
			_ladder_row.add_child(step_wrap)

			var marker_txt: String = "★ POSISI" if is_cur else ("▲ TUJUAN" if is_next else ("✓ LULUS" if unlocked else "%d RP" % base_rp))
			var marker_col: Color = GOLD if is_cur else (Color(0.32, 0.98, 0.70) if is_next else (Color(0.56, 0.90, 0.74) if unlocked else Color(0.58, 0.68, 0.84)))
			step_wrap.add_child(UiTheme.label(marker_txt, 10, marker_col, 3))

			var box := PanelContainer.new()
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var step_h: int = 94 + i * 11
			box.custom_minimum_size = Vector2(0, step_h)
			var bg_c: Color = Color(t_col.r * 0.28, t_col.g * 0.28, t_col.b * 0.38, 0.88) if is_sel else (Color(t_col.r * 0.18, t_col.g * 0.18, t_col.b * 0.28, 0.82) if (is_cur or unlocked) else Color(0.03, 0.07, 0.16, 0.78))
			var bd_c: Color = GOLD if is_cur else (NEON if is_sel else (Color(0.30, 0.96, 0.68) if is_next else (t_col if unlocked else Color(0.24, 0.36, 0.56, 0.55))))
			var sb := LobbyKit.neon_box(bg_c, 12, bd_c, 3 if (is_cur or is_sel) else 2, 0.65 if (is_cur or is_sel) else (0.28 if unlocked else 0.0), 5)
			box.add_theme_stylebox_override("panel", sb)
			step_wrap.add_child(box)

			var ivb := VBoxContainer.new()
			ivb.alignment = BoxContainer.ALIGNMENT_CENTER
			ivb.add_theme_constant_override("separation", 1)
			box.add_child(ivb)

			var emb := CyberPageKit.RankEmblemWidget.new(i, 48.0 if i < 6 else 54.0, is_cur or is_sel)
			emb.set_rank(i, not unlocked and not is_sel)
			ivb.add_child(emb)

			var ttl := UiTheme.label(String(td["title"]), 10, GOLD if (is_cur or is_sel) else Color(1, 1, 1), 3)
			LobbyKit.slant(ttl)
			ivb.add_child(ttl)

			var st_lbl := UiTheme.label("%d★" % int(td["stars"]), 10, GOLD if (is_cur or unlocked or is_sel) else Color(0.62, 0.72, 0.88), 2)
			ivb.add_child(st_lbl)

			UiTheme.ignore_mouse(box)
			var cap_i: int = i
			UiTheme.make_tap(box, func(): _select_major(cap_i))

	# 2. Kartu Divisi Sub-Rank (C -> B -> A) atau Kartu Agung Legendary 7★
	var sel_td: Dictionary = MAJOR_TIERS[sel_idx]
	var sel_subs: Array = sel_td["sub_mins"]
	var sel_col: Color = sel_td["col"]
	var cap_rp: int = int(sel_td["cap"])
	var star_str: String = CyberPageKit.stars_text(sel_idx)

	if _sub_hdr_lbl != null:
		var range_txt: String = ("%d+ RP · TAHTA PUNCAK 7 BINTANG" % int(sel_subs[0])) if sel_subs.size() == 1 else ("%d – %d RP · %d BINTANG" % [int(sel_subs[0]), cap_rp - 1, int(sel_td["stars"])])
		_sub_hdr_lbl.text = "DIVISI %s  ·  %s" % [String(sel_td["key"]).to_upper(), range_txt]

	if _sub_row != null:
		for ch in _sub_row.get_children():
			ch.queue_free()
		var labels: Array = ["C", "B", "A"] if sel_subs.size() == 3 else ["PEAK"]
		var roms: Array = ["DIVISI III", "DIVISI II", "DIVISI I"] if sel_subs.size() == 3 else ["EMBLEM KERAJAAN · 7 BINTANG"]

		for s_i in range(sel_subs.size()):
			var req_rp: int = int(sel_subs[s_i])
			var next_rp: int = int(sel_subs[s_i + 1]) if (s_i + 1 < sel_subs.size()) else cap_rp
			var sub_label: String = ("%s %s" % [String(sel_td["key"]), String(labels[s_i])]) if sel_subs.size() == 3 else "LEGENDARY"
			var is_exact: bool = (sub_label.to_lower() == tier_s.to_lower())
			var done_sub: bool = rp >= req_rp

			var div_ac: Color = GOLD if is_exact else (Color(0.24, 0.92, 0.62) if done_sub else sel_col)
			var div_card := CyberPageKit.CyberGlassPanel.new(div_ac, 10, 14, 0.58 if is_exact else 0.28, 0.78 if is_exact else 0.68)
			div_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			div_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_sub_row.add_child(div_card)

			var dvb := VBoxContainer.new()
			dvb.alignment = BoxContainer.ALIGNMENT_CENTER
			dvb.add_theme_constant_override("separation", 4)
			div_card.add_child(dvb)

			dvb.add_child(UiTheme.label(String(roms[s_i]), 10, Color(0.72, 0.88, 1.0), 2))

			var d_emb := CyberPageKit.RankEmblemWidget.new(sel_idx, 72.0 if sel_subs.size() == 1 else 60.0, is_exact or sel_subs.size() == 1)
			d_emb.set_rank(sel_idx, not done_sub and not is_exact)
			dvb.add_child(d_emb)

			dvb.add_child(UiTheme.label(star_str, 13 if sel_subs.size() == 1 else 11, GOLD, 3))

			var d_name := UiTheme.label(sub_label.to_upper(), 17 if sel_subs.size() == 1 else 15, GOLD if is_exact else Color(1, 1, 1), 4)
			LobbyKit.slant(d_name)
			dvb.add_child(d_name)

			dvb.add_child(UiTheme.label("Syarat: %d RP" % req_rp, 11, Color(0.78, 0.92, 1.0), 2))

			var span: int = maxi(1, next_rp - req_rp)
			var div_pct: float = 100.0 if (rp >= next_rp and sel_subs.size() > 1) else (100.0 if (sel_subs.size() == 1 and rp >= req_rp) else clampf(float(rp - req_rp) * 100.0 / float(span), 0.0, 100.0))
			if rp < req_rp:
				div_pct = 0.0
			var pbar := CyberPageKit.cyber_bar(9.0, GOLD if is_exact else (Color(0.22, 0.94, 0.60) if done_sub else NEON))
			pbar.value = div_pct
			dvb.add_child(pbar)

			var st_txt: String = "★ POSISI SAAT INI" if is_exact else ("✓ TERCAPAI" if done_sub else "Kurang +%d RP" % maxi(0, req_rp - rp))
			var st_bg: Color = Color(0.84, 0.56, 0.10) if is_exact else (Color(0.12, 0.62, 0.36) if done_sub else Color(0.16, 0.24, 0.42))
			var st_fg: Color = Color(1, 0.98, 0.88) if is_exact else (Color(0.86, 1.0, 0.92) if done_sub else Color(0.78, 0.88, 1.0))
			var p_center := CenterContainer.new()
			p_center.add_child(LobbyKit.pill(st_txt, st_bg, st_fg))
			dvb.add_child(p_center)
