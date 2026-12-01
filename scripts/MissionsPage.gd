extends VBoxContainer
# MissionsPage.gd — Halaman mandiri Battle Pass & Misi Harian modern:
# Atas: Lencana Level Pass dinamis + 8 Kartu Tier Battle Pass horizontal yang selalu ikut level pemain.
# Bawah: Kartu Misi Harian berikon kategori, reward pills (+XP/+RP), progress bar tebal, & tombol Klaim Semua.

const UiTheme = preload("res://scripts/UiTheme.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)
const COPPER: Color = Color(0.95, 0.54, 0.16)

signal back_requested

var _daily_reset_lbl: Label = null
var _claim_all_btn: Button = null
var _pass_lv_lbl: Label = null
var _pass_xp_lbl: Label = null
var _bp_bar: ProgressBar = null
var _timer_lbl: Label = null
var _bp_nodes_row: HBoxContainer = null
var _missions_hdr_lbl: Label = null
var _status_lbl: Label = null
var _list_box: VBoxContainer = null
var _countdown_timer: Timer = null
var _last_missions: Array = []
var _claiming_all: bool = false

const BP_TIER_STYLE: Array = [
	{"ico": "⭐", "tag": "XP SURGE", "col": Color(0.20, 0.82, 1.0)},
	{"ico": "📈", "tag": "RP BOOST", "col": Color(0.24, 0.90, 0.62)},
	{"ico": "🏆", "tag": "VP PRESTASI", "col": Color(1.0, 0.78, 0.16)},
	{"ico": "⚡", "tag": "SPARK PRO", "col": Color(0.96, 0.56, 0.16)},
	{"ico": "🔥", "tag": "ELITE PASS", "col": Color(1.0, 0.36, 0.28)},
	{"ico": "💎", "tag": "CREST GEM", "col": Color(0.32, 0.92, 1.0)},
	{"ico": "🛡️", "tag": "VANGUARD", "col": Color(0.68, 0.44, 0.98)},
	{"ico": "👑", "tag": "APEX CROWN", "col": Color(1.0, 0.84, 0.18)},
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
	if rc.has_signal("missions_loaded") and not rc.missions_loaded.is_connected(_on_missions_loaded):
		rc.missions_loaded.connect(_on_missions_loaded)
	if rc.has_signal("mission_claimed") and not rc.mission_claimed.is_connected(_on_mission_claimed):
		rc.mission_claimed.connect(_on_mission_claimed)

func _panel_sb(bg: Color, border: Color, pad: int = 12, radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(pad)
	return sb

func _build_ui() -> void:
	# 1. Header Bar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	add_child(head)

	var back_b := UiTheme.btn("◀ Kembali", Color(0.22, 0.30, 0.46), 15, Vector2(130, 42))
	back_b.pressed.connect(func(): back_requested.emit())
	head.add_child(back_b)

	var title_l := UiTheme.label("🎖️ BATTLE PASS & MISI HARIAN", 24, GOLD, 6)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)

	_daily_reset_lbl = UiTheme.pill("🕒 Reset: --j --m", Color(0.08, 0.17, 0.34), Color(0.76, 0.94, 1.0))
	head.add_child(_daily_reset_lbl)

	_claim_all_btn = UiTheme.btn("✨ KLAIM SEMUA", Color(0.12, 0.72, 0.42), 13, Vector2(138, 42))
	_claim_all_btn.visible = false
	_claim_all_btn.pressed.connect(_on_claim_all_pressed)
	head.add_child(_claim_all_btn)

	var sync_b := UiTheme.btn("🔄 REFRESH", Color(0.10, 0.52, 0.86), 14, Vector2(114, 42))
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if _status_lbl != null:
				_status_lbl.text = "Menyinkronkan Pass & Misi Harian..."
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	)
	head.add_child(sync_b)

	_countdown_timer = Timer.new()
	_countdown_timer.wait_time = 30.0
	_countdown_timer.autostart = true
	_countdown_timer.timeout.connect(_update_timers)
	add_child(_countdown_timer)

	# 2. Battle Pass Track Card (Lencana Level Kiri + 8 Kartu Tier Kanan)
	var bp_card := PanelContainer.new()
	bp_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.09, 0.24, 0.96), Color(GOLD.r, GOLD.g, GOLD.b, 0.82), 12, 16))
	add_child(bp_card)

	var bp_hb := HBoxContainer.new()
	bp_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp_hb.add_theme_constant_override("separation", 12)
	bp_card.add_child(bp_hb)

	# Kiri: Kotak Lencana Level Pass Dinamis
	var lv_box := PanelContainer.new()
	lv_box.custom_minimum_size = Vector2(220, 148)
	lv_box.add_theme_stylebox_override("panel", _panel_sb(Color(0.10, 0.14, 0.30, 0.96), Color(GOLD.r, GOLD.g, GOLD.b, 0.90), 10, 14))
	bp_hb.add_child(lv_box)

	var lv_vb := VBoxContainer.new()
	lv_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	lv_vb.add_theme_constant_override("separation", 4)
	lv_box.add_child(lv_vb)

	lv_vb.add_child(UiTheme.label("SEASON BATTLE PASS", 11, NEON, 2))

	_pass_lv_lbl = UiTheme.label("LV.1", 30, GOLD, 6)
	lv_vb.add_child(_pass_lv_lbl)

	_pass_xp_lbl = UiTheme.label("0 / 100 XP", 12, Color(0.92, 0.97, 1.0), 2)
	lv_vb.add_child(_pass_xp_lbl)

	_bp_bar = ProgressBar.new()
	_bp_bar.min_value = 0.0
	_bp_bar.max_value = 100.0
	_bp_bar.value = 0.0
	_bp_bar.show_percentage = false
	_bp_bar.custom_minimum_size = Vector2(0, 12)
	var b_bg := StyleBoxFlat.new()
	b_bg.bg_color = Color(0.04, 0.08, 0.18, 0.96)
	b_bg.set_corner_radius_all(6)
	var b_fill := StyleBoxFlat.new()
	b_fill.bg_color = GOLD
	b_fill.set_corner_radius_all(6)
	_bp_bar.add_theme_stylebox_override("background", b_bg)
	_bp_bar.add_theme_stylebox_override("fill", b_fill)
	lv_vb.add_child(_bp_bar)

	_timer_lbl = UiTheme.label("⏳ Season aktif", 11, Color(0.72, 0.90, 1.0), 2)
	lv_vb.add_child(_timer_lbl)

	# Kanan: 8 Kartu Tier Horizontal Scrollable
	var sc_bp := ScrollContainer.new()
	sc_bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_bp.custom_minimum_size = Vector2(0, 148)
	sc_bp.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bp_hb.add_child(sc_bp)

	_bp_nodes_row = HBoxContainer.new()
	_bp_nodes_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bp_nodes_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bp_nodes_row.add_theme_constant_override("separation", 8)
	sc_bp.add_child(_bp_nodes_row)

	# 3. Daily Missions Card
	var list_card := PanelContainer.new()
	list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.96), Color(0.24, 0.48, 0.80, 0.72), 12, 16))
	add_child(list_card)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 8)
	list_card.add_child(list_vb)

	var sub_hdr := HBoxContainer.new()
	sub_hdr.add_theme_constant_override("separation", 8)
	list_vb.add_child(sub_hdr)

	_missions_hdr_lbl = UiTheme.label("🎯 MISI HARIAN AKTIF", 14, GOLD, 3)
	_missions_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_missions_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_hdr.add_child(_missions_hdr_lbl)

	_status_lbl = UiTheme.label("Selesaikan misi harian untuk naikkan Level Pass & RP!", 12, Color(0.62, 0.96, 0.82), 2)
	sub_hdr.add_child(_status_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)

func _level_progress_from_xp(total_xp: int) -> Dictionary:
	var lv: int = 1
	var req: int = 100
	var rem: int = maxi(0, total_xp)
	while rem >= req and lv < 999:
		rem -= req
		lv += 1
		req += 50
	return {"level": lv, "in_lv": rem, "req": req}

func _mission_visual(mid: String, title: String) -> Dictionary:
	var s: String = (mid + " " + title).to_lower()
	if s.contains("win") or s.contains("menang"):
		return {"ico": "🏆", "bg": Color(0.46, 0.30, 0.06), "bd": GOLD}
	if s.contains("destroy") or s.contains("markas") or s.contains("boss") or s.contains("obj"):
		return {"ico": "💥", "bg": Color(0.46, 0.18, 0.08), "bd": COPPER}
	if s.contains("elim") or s.contains("kill") or s.contains("kalah") or s.contains("unit"):
		return {"ico": "🎯", "bg": Color(0.08, 0.30, 0.44), "bd": NEON}
	return {"ico": "🎮", "bg": Color(0.24, 0.14, 0.44), "bd": Color(0.72, 0.48, 1.0)}

func _update_timers() -> void:
	if _daily_reset_lbl != null:
		var wib_sec: int = int(Time.get_unix_time_from_system()) + 7 * 3600
		var sec_in_day: int = posmod(wib_sec, 86400)
		var rem_s: int = maxi(0, 86400 - sec_in_day)
		var hrs: int = rem_s / 3600
		var mins: int = (rem_s % 3600) / 60
		_daily_reset_lbl.text = "🕒 Reset Harian: %02dj %02dm" % [hrs, mins]

	if _timer_lbl != null:
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null and rc.has_method("season_remaining_text"):
			var s_rem: String = String(rc.season_remaining_text())
			_timer_lbl.text = ("⏳ Season: %s" % s_rem) if s_rem != "" else "⏳ Season Aktif"
		else:
			_timer_lbl.text = "⏳ Season Aktif"

func _refresh_bp_track(xp: int) -> void:
	var lp: Dictionary = _level_progress_from_xp(xp)
	var lv_n: int = int(lp["level"])
	var in_lv: int = int(lp["in_lv"])
	var req_lv: int = maxi(1, int(lp["req"]))

	if _pass_lv_lbl != null:
		_pass_lv_lbl.text = "LV.%d" % lv_n
	if _pass_xp_lbl != null:
		_pass_xp_lbl.text = "%d / %d XP (Total %d)" % [in_lv, req_lv, xp]
	if _bp_bar != null:
		_bp_bar.value = clampf(float(in_lv) * 100.0 / float(req_lv), 0.0, 100.0)
	_update_timers()

	if _bp_nodes_row == null:
		return
	for ch in _bp_nodes_row.get_children():
		ch.queue_free()

	# Tampilkan 8 kartu tier yang selalu berpusat pada blok level aktif pemain (1..8, 9..16, dst.)
	var start_lv: int = maxi(1, ((lv_n - 1) / 8) * 8 + 1)
	for offset in range(8):
		var t_lv: int = start_lv + offset
		var st_d: Dictionary = BP_TIER_STYLE[(t_lv - 1) % BP_TIER_STYLE.size()]
		var t_col: Color = st_d["col"]
		var passed: bool = lv_n > t_lv
		var is_cur: bool = (lv_n == t_lv)

		var t_card := PanelContainer.new()
		t_card.custom_minimum_size = Vector2(108, 136)
		t_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg_c: Color = Color(t_col.r * 0.28, t_col.g * 0.28, t_col.b * 0.36, 0.96) if is_cur else (Color(0.22, 0.16, 0.05, 0.94) if passed else Color(0.05, 0.10, 0.22, 0.90))
		var bd_c: Color = NEON if is_cur else (GOLD if passed else Color(0.24, 0.36, 0.56, 0.55))
		var t_sb := _panel_sb(bg_c, bd_c, 6, 12)
		if is_cur:
			t_sb.set_border_width_all(3)
			t_sb.shadow_color = Color(NEON.r, NEON.g, NEON.b, 0.42)
			t_sb.shadow_size = 8
		t_card.add_theme_stylebox_override("panel", t_sb)
		_bp_nodes_row.add_child(t_card)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.add_theme_constant_override("separation", 4)
		t_card.add_child(tvb)

		tvb.add_child(UiTheme.label("TIER %d" % t_lv, 11, NEON if is_cur else (GOLD if passed else Color(0.68, 0.80, 0.96)), 2))
		tvb.add_child(UiTheme.label(String(st_d["ico"]), 24, Color(1, 1, 1), 2))
		tvb.add_child(UiTheme.label(String(st_d["tag"]), 10, Color(1, 1, 1) if (is_cur or passed) else Color(0.68, 0.78, 0.92), 2))

		var st_txt: String = "🎯 AKTIF" if is_cur else ("✓ LULUS" if passed else "🔒 LV.%d" % t_lv)
		var st_bg: Color = Color(0.08, 0.44, 0.68) if is_cur else (Color(0.64, 0.44, 0.06) if passed else Color(0.10, 0.15, 0.28))
		var st_fg: Color = Color(0.92, 1.0, 1.0) if is_cur else (Color(1.0, 0.96, 0.82) if passed else Color(0.68, 0.78, 0.94))
		var p_wrap := CenterContainer.new()
		var p_lbl := UiTheme.pill(st_txt, st_bg, st_fg)
		p_lbl.add_theme_font_size_override("font_size", 10)
		p_wrap.add_child(p_lbl)
		tvb.add_child(p_wrap)

func _on_claim_all_pressed() -> void:
	_claiming_all = true
	_claim_next_ready()

func _claim_next_ready() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null or not rc.has_method("claim_mission"):
		_claiming_all = false
		return
	for m in _last_missions:
		if m is Dictionary:
			var d: Dictionary = m as Dictionary
			var prog: int = int(d.get("progress", 0))
			var tgt: int = maxi(1, int(d.get("target", 1)))
			if int(d.get("claimed", 0)) == 0 and prog >= tgt:
				if _status_lbl != null:
					_status_lbl.text = "Mengklaim hadiah %s..." % String(d.get("title", "Misi"))
				rc.claim_mission(String(d.get("mission_id", "")))
				return
	_claiming_all = false

func refresh() -> void:
	_connect_client()
	var rc: Node = get_node_or_null("/root/RankingClient")
	var xp: int = 0
	if rc != null:
		if "daily_missions" in rc and rc.daily_missions is Array:
			_last_missions = rc.daily_missions
		if "local_xp" in rc:
			xp = int(rc.local_xp)
		if rc.has_method("fetch_missions"):
			rc.fetch_missions()
	_refresh_bp_track(xp)
	_render_list()

func refresh_all() -> void:
	refresh()

func _on_missions_loaded(ok: bool, missions: Array, _day_key: String) -> void:
	_last_missions = missions
	var rc: Node = get_node_or_null("/root/RankingClient")
	var xp: int = int(rc.local_xp) if (rc != null and "local_xp" in rc) else 0
	_refresh_bp_track(xp)
	if _status_lbl != null:
		_status_lbl.text = "✓ Misi Harian tersinkron ke server" if ok else "Mode offline · cache misi lokal"
	_render_list()

func _on_mission_claimed(ok: bool, mission_id: String, rxp: int, rrp: int) -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and "daily_missions" in rc and rc.daily_missions is Array:
		_last_missions = rc.daily_missions
	var xp: int = int(rc.local_xp) if (rc != null and "local_xp" in rc) else 0
	if _status_lbl != null:
		_status_lbl.text = ("🎁 Hadiah diklaim (+%d XP, +%d RP)!" % [rxp, rrp]) if ok else ("⚠️ Gagal klaim misi %s" % mission_id)
	_refresh_bp_track(xp)
	_render_list()
	if ok and _claiming_all:
		_claim_next_ready()
	else:
		_claiming_all = false

func _render_list() -> void:
	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	var total_n: int = 0
	var done_n: int = 0
	var ready_n: int = 0
	for m in _last_missions:
		if m is Dictionary:
			total_n += 1
			var d0: Dictionary = m as Dictionary
			var done0: bool = int(d0.get("progress", 0)) >= maxi(1, int(d0.get("target", 1)))
			if done0:
				done_n += 1
				if int(d0.get("claimed", 0)) == 0:
					ready_n += 1

	if _missions_hdr_lbl != null:
		var rc0: Node = get_node_or_null("/root/RankingClient")
		var dk_s: String = String(rc0.day_key_wib) if (rc0 != null and "day_key_wib" in rc0 and String(rc0.day_key_wib) != "") else ""
		var dk_tag: String = (" · %s" % dk_s) if dk_s != "" else ""
		_missions_hdr_lbl.text = "🎯 MISI HARIAN AKTIF (Selesai: %d/%d)%s" % [done_n, total_n, dk_tag]
	if _claim_all_btn != null:
		_claim_all_btn.visible = ready_n > 0
		_claim_all_btn.text = "✨ KLAIM SEMUA (%d)" % ready_n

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
		var pct: int = clampi(int(round(float(prog) * 100.0 / float(tgt))), 0, 100)
		var vis: Dictionary = _mission_visual(mid, title)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_col: Color = Color(0.24, 0.94, 0.56, 0.92) if (done and not claimed) else (Color(0.22, 0.62, 0.42, 0.65) if claimed else Color(NEON.r, NEON.g, NEON.b, 0.52))
		var c_bg: Color = Color(0.05, 0.14, 0.22, 0.96) if (done and not claimed) else Color(0.05, 0.10, 0.22, 0.94)
		card.add_theme_stylebox_override("panel", _panel_sb(c_bg, b_col, 10, 14))
		_list_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hb)

		# Kiri: Kotak Ikon Kategori Misi
		var ico_box := PanelContainer.new()
		ico_box.custom_minimum_size = Vector2(52, 52)
		ico_box.add_theme_stylebox_override("panel", _panel_sb(vis["bg"], vis["bd"], 4, 12))
		hb.add_child(ico_box)
		ico_box.add_child(UiTheme.label(String(vis["ico"]), 22, Color(1, 1, 1), 2))

		# Tengah: Judul + Counter + Progress Bar Tebal
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		hb.add_child(vb)

		var t_row := HBoxContainer.new()
		t_row.add_theme_constant_override("separation", 8)
		vb.add_child(t_row)

		var tl := UiTheme.label(title, 15, Color(1, 1, 1), 3)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_row.add_child(tl)

		var cnt_txt: String = "SELESAI ✓" if done else ("%d / %d" % [prog, tgt])
		var cnt_col: Color = Color(0.32, 0.98, 0.64) if done else GOLD
		t_row.add_child(UiTheme.label(cnt_txt, 13, cnt_col, 3))

		var m_bar := ProgressBar.new()
		m_bar.min_value = 0.0
		m_bar.max_value = float(tgt)
		m_bar.value = float(mini(prog, tgt))
		m_bar.show_percentage = false
		m_bar.custom_minimum_size = Vector2(0, 11)
		var m_bg := StyleBoxFlat.new()
		m_bg.bg_color = Color(0.03, 0.08, 0.18, 0.96)
		m_bg.set_corner_radius_all(5)
		var m_fill := StyleBoxFlat.new()
		m_fill.bg_color = Color(0.20, 0.92, 0.56, 0.96) if done else Color(0.18, 0.88, 1.0, 0.92)
		m_fill.set_corner_radius_all(5)
		m_bar.add_theme_stylebox_override("background", m_bg)
		m_bar.add_theme_stylebox_override("fill", m_fill)
		vb.add_child(m_bar)

		# Kanan: Reward Pills (+XP / +RP) + Tombol Aksi
		var rew_vb := VBoxContainer.new()
		rew_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		rew_vb.add_theme_constant_override("separation", 4)
		hb.add_child(rew_vb)

		var xp_pill := UiTheme.pill("⭐ +%d XP" % rxp, Color(0.24, 0.16, 0.04), GOLD)
		xp_pill.add_theme_font_size_override("font_size", 11)
		rew_vb.add_child(xp_pill)

		var rp_pill := UiTheme.pill("📈 +%d RP" % rrp, Color(0.06, 0.24, 0.36), Color(0.56, 0.96, 1.0))
		rp_pill.add_theme_font_size_override("font_size", 11)
		rew_vb.add_child(rp_pill)

		if claimed:
			var cl_b := UiTheme.btn("✓ DIKLAIM", Color(0.14, 0.38, 0.26), 13, Vector2(118, 46))
			cl_b.disabled = true
			hb.add_child(cl_b)
		elif done:
			var mid_cap: String = mid
			var claim_b := UiTheme.btn("🎁 KLAIM!", Color(0.12, 0.78, 0.44), 14, Vector2(118, 46))
			claim_b.pressed.connect(func():
				var rc: Node = get_node_or_null("/root/RankingClient")
				if rc != null and rc.has_method("claim_mission"):
					rc.claim_mission(mid_cap)
			)
			hb.add_child(claim_b)
		else:
			var pr_b := UiTheme.btn("%d%%" % pct, Color(0.14, 0.22, 0.36), 13, Vector2(118, 46))
			pr_b.disabled = true
			hb.add_child(pr_b)
