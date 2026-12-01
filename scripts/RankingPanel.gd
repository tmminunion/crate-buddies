extends VBoxContainer
# RankingPanel.gd — Panel UI Leaderboard Season, Misi Harian (dengan tombol Klaim) & Rekam Jejak Rival (Head-to-Head).
# Memakai gaya visual neon gelap yang selaras dengan LobbyMenu / ProfilePage & terhubung ke RankingClient.

const UiTheme = preload("res://scripts/UiTheme.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const CyberPageKit = preload("res://scripts/CyberPageKit.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)

signal back_requested

var _season_lbl: Label = null
var _me_lbl: Label = null
var _next_tier_lbl: Label = null
var _tier_prog_bar: ProgressBar = null
var _status_lbl: Label = null
var _tab_lb_btn: Button = null
var _tab_mis_btn: Button = null
var _tab_riv_btn: Button = null
var _tab_hist_btn: Button = null
var _list_box: VBoxContainer = null
var _active_tab: String = "lb" # "lb" | "missions" | "rivals"

var _last_lb_rows: Array = []
var _last_missions: Array = []
var _last_rivals: Array = []
var _last_history: Array = []

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_connect_client()
	_build_ui()
	refresh_all()

func _connect_client() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_signal("leaderboard_loaded") and not rc.leaderboard_loaded.is_connected(_on_lb_loaded):
		rc.leaderboard_loaded.connect(_on_lb_loaded)
	if rc.has_signal("missions_loaded") and not rc.missions_loaded.is_connected(_on_missions_loaded):
		rc.missions_loaded.connect(_on_missions_loaded)
	if rc.has_signal("mission_claimed") and not rc.mission_claimed.is_connected(_on_mission_claimed):
		rc.mission_claimed.connect(_on_mission_claimed)
	if rc.has_signal("sync_completed") and not rc.sync_completed.is_connected(_on_sync_completed):
		rc.sync_completed.connect(_on_sync_completed)

func _panel_sb(bg: Color, border: Color, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(16)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(pad)
	return sb

func _build_ui() -> void:
	# Header Futuristik Pita Heksagon
	var sync_b := LobbyKit.plate("SYNC", NEON, 14, Vector2(96, 44))
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if _status_lbl != null:
				_status_lbl.text = "Menyinkronkan ke server ranking..."
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_leaderboard"):
				rc.fetch_leaderboard(25)
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	)
	var head := CyberPageKit.page_header(
		"LEADERBOARD & RIVAL",
		"PERINGKAT GLOBAL MUSIM AKTIF",
		GOLD,
		[sync_b],
		func(): back_requested.emit()
	)
	add_child(head)

	# Info Season & Ringkasan Pemain (panel kaca bersiku HUD, padat 2 baris + cyber bar)
	var info_card := CyberPageKit.CyberGlassPanel.new(NEON, 10, 14, 0.36, 0.76)
	add_child(info_card)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 5)
	info_card.add_child(info_vb)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	info_vb.add_child(r1)

	_season_lbl = UiTheme.label("Season: S1-2026", 14, GOLD, 3)
	_season_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_season_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	LobbyKit.slant(_season_lbl)
	r1.add_child(_season_lbl)

	_status_lbl = UiTheme.label("Data lokal siap · Klik SYNC untuk memperbarui", 11, Color(0.68, 0.90, 1.0), 2)
	r1.add_child(_status_lbl)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	info_vb.add_child(r2)

	_me_lbl = UiTheme.label("Tier: Rookie C · 100 RP · XP: 0", 14, Color(1, 1, 1), 3)
	_me_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_me_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(_me_lbl)

	_next_tier_lbl = UiTheme.label("Target berikutnya: memuat...", 12, Color(0.32, 0.96, 0.68), 2)
	r2.add_child(_next_tier_lbl)

	_tier_prog_bar = CyberPageKit.cyber_bar(9.0, Color(0.18, 0.92, 0.62))
	info_vb.add_child(_tier_prog_bar)

	# Tab switcher: Leaderboard | Misi Harian | Rival | Riwayat
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	add_child(tabs)

	_tab_lb_btn = LobbyKit.btn("LEADERBOARD", Color(0.12, 0.56, 0.90), 14, Vector2(0, 40))
	_tab_lb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_lb_btn.pressed.connect(func(): _set_tab("lb"))
	tabs.add_child(_tab_lb_btn)

	_tab_mis_btn = LobbyKit.btn("MISI HARIAN", Color(0.14, 0.68, 0.52), 14, Vector2(0, 40))
	_tab_mis_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_mis_btn.pressed.connect(func(): _set_tab("missions"))
	tabs.add_child(_tab_mis_btn)

	_tab_riv_btn = LobbyKit.btn("RIVAL (H2H)", Color(0.84, 0.42, 0.16), 14, Vector2(0, 40))
	_tab_riv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_riv_btn.pressed.connect(func(): _set_tab("rivals"))
	tabs.add_child(_tab_riv_btn)

	_tab_hist_btn = LobbyKit.btn("RIWAYAT", Color(0.54, 0.34, 0.92), 14, Vector2(0, 40))
	_tab_hist_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_hist_btn.pressed.connect(func(): _set_tab("history"))
	tabs.add_child(_tab_hist_btn)

	# Scrollable content area (panel kaca bersiku HUD)
	var list_card := CyberPageKit.CyberGlassPanel.new(NEON, 10, 16, 0.32, 0.74)
	list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(list_card)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)

func _set_tab(t: String) -> void:
	_active_tab = t
	_render_active_tab()

func refresh_all() -> void:
	_connect_client()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null:
		if "active_season" in rc and _season_lbl != null:
			_season_lbl.text = "Season Aktif: %s" % String(rc.active_season)
		_update_me_label()
		if "cached_leaderboard" in rc and rc.cached_leaderboard is Array:
			_last_lb_rows = rc.cached_leaderboard
		if "daily_missions" in rc and rc.daily_missions is Array:
			_last_missions = rc.daily_missions
		if "rivals_local" in rc and rc.rivals_local is Dictionary:
			var arr: Array = []
			for k in rc.rivals_local.keys():
				if rc.rivals_local[k] is Dictionary:
					arr.append(rc.rivals_local[k])
			_last_rivals = arr
		if "match_history_local" in rc and rc.match_history_local is Array:
			_last_history = rc.match_history_local
		if rc.has_method("fetch_leaderboard"):
			rc.fetch_leaderboard(25)
		if rc.has_method("fetch_missions"):
			rc.fetch_missions()
	_render_active_tab()

func _on_lb_loaded(ok: bool, data: Dictionary) -> void:
	if data.has("leaderboard") and data["leaderboard"] is Array:
		_last_lb_rows = data["leaderboard"]
	if data.has("season") and data["season"] is Dictionary and _season_lbl != null:
		var s: Dictionary = data["season"] as Dictionary
		_season_lbl.text = "Season: %s (%s)" % [String(s.get("title", "Season")), String(s.get("season_id", ""))]
	if data.has("rivals") and data["rivals"] is Array and not (data["rivals"] as Array).is_empty():
		_last_rivals = data["rivals"]
	if _status_lbl != null:
		_status_lbl.text = "Leaderboard tersinkron ke server" if ok else "Menampilkan cache lokal (offline / belum tersinkron)"
	_update_me_label()
	if _active_tab in ["lb", "rivals"]:
		_render_active_tab()

func _on_missions_loaded(ok: bool, missions: Array, day_key: String) -> void:
	_last_missions = missions
	if _status_lbl != null:
		_status_lbl.text = "Misi Harian (%s) diperbarui" % day_key if ok else "Misi Harian lokal (%s)" % day_key
	if _active_tab == "missions":
		_render_active_tab()

func _on_mission_claimed(ok: bool, mission_id: String, rxp: int, rrp: int) -> void:
	if _status_lbl != null:
		_status_lbl.text = ("Hadiah misi %s diklaim (+%d XP, +%d RP)!" % [mission_id, rxp, rrp]) if ok else "Gagal mengklaim hadiah misi"
	_update_me_label()
	_render_active_tab()

func _on_sync_completed(ok: bool, info: Dictionary) -> void:
	if _status_lbl != null:
		if ok:
			_status_lbl.text = "Hasil pertandingan berhasil dikirim ke server ranking"
		else:
			var p: int = int(info.get("pending", 0))
			_status_lbl.text = "Tersimpan lokal (%d antrean menunggu koneksi)" % p
	_update_me_label()

func _update_me_label() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and _me_lbl != null:
		var q_cnt: int = rc.pending_queue.size() if ("pending_queue" in rc and rc.pending_queue is Array) else 0
		var lv_n: int = int(rc.get_player_level()) if rc.has_method("get_player_level") else 1
		_me_lbl.text = "%s · Lv.%d · %s (%d RP) · XP: %d · Antrean: %d" % [
			String(rc.nickname), lv_n, rc.format_tier_badge(String(rc.tier)), int(rc.rank_points), int(rc.local_xp), q_cnt
		]
		if rc.has_method("next_tier_info"):
			var nti: Dictionary = rc.next_tier_info(int(rc.rank_points))
			if _tier_prog_bar != null:
				_tier_prog_bar.value = float(nti.get("ratio", 0.0)) * 100.0
			if _next_tier_lbl != null:
				if bool(nti.get("is_max", false)):
					_next_tier_lbl.text = "👑 Puncak Rank Tercapai: LEGENDARY (%d RP)" % int(rc.rank_points)
				else:
					var next_t: String = String(nti.get("next_tier", ""))
					var rem_rp: int = int(nti.get("remaining_rp", 0))
					var next_b: String = str(rc.tier_badge(next_t)) + " " if rc.has_method("tier_badge") else ""
					_next_tier_lbl.text = "Target berikutnya: %s%s (+%d RP lagi)" % [next_b, next_t, rem_rp]

func _render_active_tab() -> void:
	if _tab_lb_btn != null:
		LobbyKit.style_segment(_tab_lb_btn, _active_tab == "lb", Color(0.12, 0.56, 0.90))
	if _tab_mis_btn != null:
		LobbyKit.style_segment(_tab_mis_btn, _active_tab == "missions", Color(0.14, 0.68, 0.52))
	if _tab_riv_btn != null:
		LobbyKit.style_segment(_tab_riv_btn, _active_tab == "rivals", Color(0.84, 0.42, 0.16))
	if _tab_hist_btn != null:
		LobbyKit.style_segment(_tab_hist_btn, _active_tab == "history", Color(0.54, 0.34, 0.92))

	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	if _active_tab == "lb":
		_render_leaderboard()
	elif _active_tab == "missions":
		_render_missions()
	elif _active_tab == "rivals":
		_render_rivals()
	else:
		_render_history()

func _make_row_card(border_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.19, 0.80), 12, border_col, 2, 0.20, 8))
	return p

func _render_leaderboard() -> void:
	if _last_lb_rows.is_empty():
		var empty_l := UiTheme.label("Belum ada data peringkat global di season ini.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	for i in range(_last_lb_rows.size()):
		var r: Variant = _last_lb_rows[i]
		if not (r is Dictionary):
			continue
		var d: Dictionary = r as Dictionary
		var rank_num: int = int(d.get("rank", i + 1))
		var nm: String = String(d.get("nickname", d.get("player_id", "Player")))
		var tr: String = String(d.get("tier", "Rookie C"))
		var rp: int = int(d.get("rank_points", 100))
		var w: int = int(d.get("wins", 0))
		var m_cnt: int = int(d.get("matches_played", 0))
		var xp: int = int(d.get("total_xp", 0))
		var m_idx: int = CyberPageKit.major_index_for_rp(rp)

		var card := _make_row_card(GOLD if rank_num <= 3 else Color(NEON.r, NEON.g, NEON.b, 0.55))
		_list_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var rk_l := UiTheme.label("#%d" % rank_num, 17, GOLD if rank_num <= 3 else NEON, 5)
		rk_l.custom_minimum_size = Vector2(44, 0)
		LobbyKit.slant(rk_l)
		hb.add_child(rk_l)

		var av_id: String = String(d.get("avatar_id", "av_01"))
		var fr_id: String = String(d.get("frame_id", "cyan"))
		var av_ring := PanelContainer.new()
		av_ring.custom_minimum_size = Vector2(40, 40)
		av_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var av_sb := StyleBoxFlat.new()
		av_sb.bg_color = Color(0.05, 0.10, 0.22)
		av_sb.set_corner_radius_all(20)
		av_sb.border_color = AvatarCatalog.frame_color(fr_id)
		av_sb.set_border_width_all(2)
		av_ring.add_theme_stylebox_override("panel", av_sb)
		hb.add_child(av_ring)
		var av_tex := TextureRect.new()
		av_tex.texture = AvatarCatalog.load_avatar(av_id)
		av_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		av_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		av_ring.add_child(av_tex)

		var emb_ico := TextureRect.new()
		emb_ico.texture = CyberPageKit.rank_texture(m_idx)
		emb_ico.custom_minimum_size = Vector2(36, 36)
		emb_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(emb_ico)

		var name_l := UiTheme.label("%s  ·  %s (%d★)" % [nm, tr, m_idx + 1], 15, Color(1, 1, 1), 4)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(name_l)

		var stat_l := UiTheme.label("%d RP · %dW/%dM · %d XP" % [rp, w, m_cnt, xp], 13, GOLD, 3)
		hb.add_child(stat_l)

func _render_missions() -> void:
	if _last_missions.is_empty():
		var empty_l := UiTheme.label("Belum ada misi harian untuk hari ini.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	for m in _last_missions:
		if not (m is Dictionary):
			continue
		var d: Dictionary = m as Dictionary
		var mid: String = String(d.get("mission_id", ""))
		var title: String = String(d.get("title", "Misi"))
		var prog: int = int(d.get("progress", 0))
		var tgt: int = maxi(1, int(d.get("target", 1)))
		var rxp: int = int(d.get("reward_xp", 50))
		var rrp: int = int(d.get("reward_rp", 15))
		var claimed: bool = int(d.get("claimed", 0)) == 1
		var done: bool = prog >= tgt

		var card := _make_row_card(Color(0.20, 0.88, 0.56, 0.85) if done else Color(NEON.r, NEON.g, NEON.b, 0.55))
		_list_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)

		var tl := UiTheme.label(title, 14, Color(1, 1, 1), 4)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)

		var pl := UiTheme.label("Progres: %d/%d  ·  Hadiah: +%d XP, +%d RP" % [prog, tgt, rxp, rrp], 12, GOLD, 3)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(pl)

		var m_bar := ProgressBar.new()
		m_bar.min_value = 0.0
		m_bar.max_value = float(tgt)
		m_bar.value = float(mini(prog, tgt))
		m_bar.show_percentage = false
		m_bar.custom_minimum_size = Vector2(0, 7)
		var m_bg := StyleBoxFlat.new()
		m_bg.bg_color = Color(0.04, 0.10, 0.22, 0.95)
		m_bg.set_corner_radius_all(3)
		var m_fill := StyleBoxFlat.new()
		m_fill.bg_color = Color(0.20, 0.88, 0.56, 0.95) if done else Color(0.18, 0.88, 1.0, 0.90)
		m_fill.set_corner_radius_all(3)
		m_bar.add_theme_stylebox_override("background", m_bg)
		m_bar.add_theme_stylebox_override("fill", m_fill)
		vb.add_child(m_bar)

		if claimed:
			var cl_l := UiTheme.label("DIKLAIM", 12, Color(0.55, 0.92, 0.68), 3)
			hb.add_child(cl_l)
		elif done:
			var mid_cap: String = mid
			var claim_b := UiTheme.btn("KLAIM", Color(0.14, 0.78, 0.44), 13, Vector2(88, 36))
			claim_b.pressed.connect(func():
				var rc: Node = get_node_or_null("/root/RankingClient")
				if rc != null and rc.has_method("claim_mission"):
					rc.claim_mission(mid_cap)
			)
			hb.add_child(claim_b)
		else:
			var prog_l := UiTheme.label("%d/%d" % [prog, tgt], 13, Color(0.65, 0.82, 0.98), 3)
			hb.add_child(prog_l)

func _render_rivals() -> void:
	if _last_rivals.is_empty():
		var empty_l := UiTheme.label("Belum ada rekam jejak pertemuan (head-to-head) dengan player lain.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	for rv in _last_rivals:
		if not (rv is Dictionary):
			continue
		var d: Dictionary = rv as Dictionary
		var opp_nm: String = String(d.get("opponent_name", d.get("opponent_id", "Rival")))
		var w: int = int(d.get("wins", 0))
		var l: int = int(d.get("losses", 0))
		var k_on: int = int(d.get("kills_on_opp", 0))
		var d_by: int = int(d.get("deaths_by_opp", 0))

		var card := _make_row_card(Color(0.95, 0.45, 0.22, 0.75))
		_list_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var nm_l := UiTheme.label("vs %s" % opp_nm, 15, Color(1, 1, 1), 4)
		nm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nm_l)

		var rec_l := UiTheme.label("W %d - L %d  ·  K %d / D %d" % [w, l, k_on, d_by], 13, GOLD, 3)
		hb.add_child(rec_l)

func _render_history() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and "match_history_local" in rc and rc.match_history_local is Array:
		_last_history = rc.match_history_local
	if _last_history.is_empty():
		var empty_l := UiTheme.label("Belum ada riwayat pertandingan tercatat.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	for item in _last_history:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var won: bool = bool(d.get("won", false))
		var mode_s: String = String(d.get("mode", "tdm")).to_upper()
		var map_s: String = String(d.get("map_id", "island"))
		var xp_d: int = int(d.get("xp_delta", 0))
		var rp_d: int = int(d.get("rp_delta", 0))
		var vp_d: int = int(d.get("vp_delta", 0))
		var k_n: int = int(d.get("kills", 0))
		var b_n: int = int(d.get("bases_destroyed", 0))
		var is_mvp: bool = bool(d.get("mvp", false))

		var card := _make_row_card(Color(0.24, 0.86, 0.52, 0.80) if won else Color(0.88, 0.34, 0.34, 0.72))
		_list_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var res_badge := UiTheme.label("WIN" if won else "LOSS", 14, Color(0.32, 0.98, 0.58) if won else Color(1.0, 0.45, 0.45), 4)
		res_badge.custom_minimum_size = Vector2(54, 0)
		hb.add_child(res_badge)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)

		var title_s: String = "%s · %s%s" % [mode_s, map_s, "  ⭐ MVP" if is_mvp else ""]
		var tl := UiTheme.label(title_s, 14, Color(1, 1, 1), 4)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)

		var sub_s: String = "K %d · Markas %d  |  +%d XP · %s%d RP · +%d VP" % [k_n, b_n, xp_d, "+" if rp_d >= 0 else "", rp_d, vp_d]
		var sl := UiTheme.label(sub_s, 12, GOLD, 2)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(sl)

func open_missions_tab() -> void:
	_set_tab("missions")
	refresh_all()
