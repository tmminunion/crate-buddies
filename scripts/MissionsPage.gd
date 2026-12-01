extends VBoxContainer
# MissionsPage.gd — Halaman mandiri Battle Pass & Misi Harian 100% Futuristik Cyberpunk:
# - Header pita heksagon neon + countdown reset harian WIB + tombol pelat KLAIM SEMUA
# - Atas: Panel kaca bersiku HUD dengan Lencana Level Pass dinamis + 8 Kartu Tier Battle Pass berpendar
# - Bawah: Kartu Misi Harian kaca neon berikon kategori, cyber progress bar, reward pills, & tombol pelat KLAIM

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const CyberPageKit = preload("res://scripts/CyberPageKit.gd")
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
	{"ico": "★", "tag": "XP SURGE", "col": Color(0.20, 0.86, 1.0)},
	{"ico": "▲", "tag": "RP BOOST", "col": Color(0.22, 0.94, 0.62)},
	{"ico": "◆", "tag": "VP PRESTASI", "col": Color(1.0, 0.80, 0.16)},
	{"ico": "⚡", "tag": "SPARK PRO", "col": Color(0.98, 0.56, 0.16)},
	{"ico": "✦", "tag": "ELITE PASS", "col": Color(1.0, 0.34, 0.36)},
	{"ico": "❖", "tag": "CREST GEM", "col": Color(0.28, 0.94, 1.0)},
	{"ico": "◈", "tag": "VANGUARD", "col": Color(0.72, 0.44, 1.0)},
	{"ico": "♛", "tag": "APEX CROWN", "col": Color(1.0, 0.84, 0.18)},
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

func _build_ui() -> void:
	# 1. Header Futuristik Pita Heksagon
	_daily_reset_lbl = LobbyKit.pill("Reset: --j --m", Color(0.14, 0.52, 0.82), Color(0.84, 0.97, 1.0))
	_claim_all_btn = LobbyKit.plate("KLAIM SEMUA", Color(0.14, 0.82, 0.48), 13, Vector2(138, 44))
	_claim_all_btn.visible = false
	_claim_all_btn.pressed.connect(_on_claim_all_pressed)

	var sync_b := LobbyKit.plate("REFRESH", NEON, 14, Vector2(106, 44))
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

	var head := CyberPageKit.page_header(
		"BATTLE PASS & MISI",
		"SEASON PASS REWARD TRACK · RESET HARIAN 00:00 WIB",
		NEON,
		[_daily_reset_lbl, _claim_all_btn, sync_b],
		func(): back_requested.emit()
	)
	add_child(head)

	_countdown_timer = Timer.new()
	_countdown_timer.wait_time = 30.0
	_countdown_timer.autostart = true
	_countdown_timer.timeout.connect(_update_timers)
	add_child(_countdown_timer)

	# 2. Battle Pass Track Card (Panel Kaca Neon Bersiku HUD)
	var bp_card := CyberPageKit.CyberGlassPanel.new(GOLD, 12, 16, 0.44, 0.76)
	add_child(bp_card)

	var bp_hb := HBoxContainer.new()
	bp_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp_hb.add_theme_constant_override("separation", 12)
	bp_card.add_child(bp_hb)

	# Kiri: Lencana Level Pass Dinamis
	var lv_box := CyberPageKit.CyberGlassPanel.new(GOLD, 10, 14, 0.55, 0.86)
	lv_box.custom_minimum_size = Vector2(224, 148)
	bp_hb.add_child(lv_box)

	var lv_vb := VBoxContainer.new()
	lv_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	lv_vb.add_theme_constant_override("separation", 4)
	lv_box.add_child(lv_vb)

	var bp_tag := UiTheme.label("SEASON BATTLE PASS", 11, NEON, 3)
	LobbyKit.slant(bp_tag)
	lv_vb.add_child(bp_tag)

	_pass_lv_lbl = UiTheme.label("LV.1", 32, GOLD, 7)
	LobbyKit.slant(_pass_lv_lbl)
	lv_vb.add_child(_pass_lv_lbl)

	_pass_xp_lbl = UiTheme.label("0 / 100 XP", 12, Color(0.92, 0.98, 1.0), 2)
	lv_vb.add_child(_pass_xp_lbl)

	_bp_bar = CyberPageKit.cyber_bar(12.0, GOLD)
	lv_vb.add_child(_bp_bar)

	_timer_lbl = UiTheme.label("Season Aktif", 11, Color(0.76, 0.92, 1.0), 2)
	lv_vb.add_child(_timer_lbl)

	# Kanan: 8 Kartu Tier Battle Pass Horizontal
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

	# 3. Daily Missions Card (Panel Kaca Neon Bersiku HUD)
	var list_card := CyberPageKit.CyberGlassPanel.new(NEON, 12, 16, 0.36, 0.74)
	list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(list_card)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 8)
	list_card.add_child(list_vb)

	_status_lbl = UiTheme.label("Selesaikan misi harian untuk naikkan Level Pass & RP!", 12, Color(0.68, 0.98, 0.86), 2)
	var sh := CyberPageKit.sec_title("MISI HARIAN AKTIF", GOLD, _status_lbl)
	for ch in sh.get_children():
		if ch is Label and ch != _status_lbl:
			_missions_hdr_lbl = ch as Label
	list_vb.add_child(sh)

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
		return {"ico": "★", "col": GOLD}
	if s.contains("destroy") or s.contains("markas") or s.contains("boss") or s.contains("obj"):
		return {"ico": "⚡", "col": COPPER}
	if s.contains("elim") or s.contains("kill") or s.contains("kalah") or s.contains("unit"):
		return {"ico": "✦", "col": NEON}
	return {"ico": "◆", "col": Color(0.74, 0.46, 1.0)}

func _update_timers() -> void:
	if _daily_reset_lbl != null:
		var wib_sec: int = int(Time.get_unix_time_from_system()) + 7 * 3600
		var sec_in_day: int = posmod(wib_sec, 86400)
		var rem_s: int = maxi(0, 86400 - sec_in_day)
		var hrs: int = rem_s / 3600
		var mins: int = (rem_s % 3600) / 60
		_daily_reset_lbl.text = "Reset Harian: %02dj %02dm" % [hrs, mins]

	if _timer_lbl != null:
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null and rc.has_method("season_remaining_text"):
			var s_rem: String = String(rc.season_remaining_text())
			_timer_lbl.text = ("Season: %s" % s_rem) if s_rem != "" else "Season Aktif"
		else:
			_timer_lbl.text = "Season Aktif"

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

	var start_lv: int = maxi(1, ((lv_n - 1) / 8) * 8 + 1)
	for offset in range(8):
		var t_lv: int = start_lv + offset
		var st_d: Dictionary = BP_TIER_STYLE[(t_lv - 1) % BP_TIER_STYLE.size()]
		var t_col: Color = st_d["col"]
		var passed: bool = lv_n > t_lv
		var is_cur: bool = (lv_n == t_lv)

		var t_card := PanelContainer.new()
		t_card.custom_minimum_size = Vector2(108, 138)
		t_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg_c: Color = Color(t_col.r * 0.24, t_col.g * 0.24, t_col.b * 0.34, 0.88) if is_cur else (Color(0.22, 0.16, 0.05, 0.84) if passed else Color(0.03, 0.08, 0.20, 0.78))
		var bd_c: Color = NEON if is_cur else (GOLD if passed else Color(0.24, 0.40, 0.64, 0.55))
		var t_sb := LobbyKit.neon_box(bg_c, 12, bd_c, 3 if is_cur else 2, 0.65 if is_cur else (0.30 if passed else 0.0), 6)
		t_card.add_theme_stylebox_override("panel", t_sb)
		_bp_nodes_row.add_child(t_card)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.add_theme_constant_override("separation", 4)
		t_card.add_child(tvb)

		var t_hdr := UiTheme.label("TIER %d" % t_lv, 11, NEON if is_cur else (GOLD if passed else Color(0.70, 0.82, 0.98)), 3)
		LobbyKit.slant(t_hdr)
		tvb.add_child(t_hdr)

		var ic_badge := PanelContainer.new()
		ic_badge.custom_minimum_size = Vector2(44, 44)
		ic_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic_badge.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(t_col.r * 0.26, t_col.g * 0.26, t_col.b * 0.34, 0.95), 12, t_col, 2, 0.45 if (is_cur or passed) else 0.12, 2))
		tvb.add_child(ic_badge)
		ic_badge.add_child(UiTheme.label(String(st_d["ico"]), 22, t_col.lightened(0.45) if (is_cur or passed) else Color(0.62, 0.72, 0.88), 3))

		tvb.add_child(UiTheme.label(String(st_d["tag"]), 10, Color(1, 1, 1) if (is_cur or passed) else Color(0.68, 0.80, 0.94), 2))

		var st_txt: String = "★ AKTIF" if is_cur else ("✓ LULUS" if passed else "LV.%d" % t_lv)
		var st_bg: Color = Color(0.10, 0.56, 0.86) if is_cur else (Color(0.76, 0.52, 0.08) if passed else Color(0.12, 0.20, 0.36))
		var st_fg: Color = Color(0.94, 1.0, 1.0) if is_cur else (Color(1.0, 0.96, 0.84) if passed else Color(0.72, 0.82, 0.96))
		var p_wrap := CenterContainer.new()
		var p_lbl := LobbyKit.pill(st_txt, st_bg, st_fg)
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
					_status_lbl.text = "Mengklaim %s..." % String(d.get("title", "Misi"))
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
		_status_lbl.text = ("✓ Hadiah diklaim (+%d XP, +%d RP)!" % [rxp, rrp]) if ok else ("Gagal klaim misi %s" % mission_id)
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
		_missions_hdr_lbl.text = "MISI HARIAN AKTIF (SELESAI %d/%d)%s" % [done_n, total_n, dk_tag]
	if _claim_all_btn != null:
		_claim_all_btn.visible = ready_n > 0
		_claim_all_btn.text = "KLAIM SEMUA (%d)" % ready_n

	if _last_missions.is_empty():
		_list_box.add_child(UiTheme.label("Belum ada misi harian untuk hari ini.", 14, Color(0.70, 0.82, 0.96), 3))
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
		var vcol: Color = vis["col"]

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_col: Color = Color(0.24, 0.96, 0.58) if (done and not claimed) else (Color(0.22, 0.64, 0.44, 0.72) if claimed else Color(vcol.r, vcol.g, vcol.b, 0.68))
		var c_bg: Color = Color(0.04, 0.14, 0.22, 0.86) if (done and not claimed) else Color(0.03, 0.08, 0.19, 0.80)
		card.add_theme_stylebox_override("panel", LobbyKit.neon_box(c_bg, 14, b_col, 2, 0.48 if (done and not claimed) else 0.18, 10))
		_list_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hb)

		# Kiri: Kotak Ikon Kategori Neon
		var ico_box := PanelContainer.new()
		ico_box.custom_minimum_size = Vector2(52, 52)
		ico_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(vcol.r * 0.24, vcol.g * 0.24, vcol.b * 0.34, 0.92), 12, vcol, 2, 0.42, 4))
		hb.add_child(ico_box)
		ico_box.add_child(UiTheme.label(String(vis["ico"]), 24, vcol.lightened(0.45), 3))

		# Tengah: Judul + Counter + Cyber Progress Bar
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
		var cnt_col: Color = Color(0.30, 0.98, 0.64) if done else GOLD
		t_row.add_child(UiTheme.label(cnt_txt, 13, cnt_col, 3))

		var m_bar := CyberPageKit.cyber_bar(11.0, Color(0.20, 0.94, 0.58) if done else NEON)
		m_bar.max_value = float(tgt)
		m_bar.value = float(mini(prog, tgt))
		vb.add_child(m_bar)

		# Kanan: Reward Pills + Tombol Pelat Neon
		var rew_vb := VBoxContainer.new()
		rew_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		rew_vb.add_theme_constant_override("separation", 4)
		hb.add_child(rew_vb)

		var xp_pill := LobbyKit.pill("+%d XP" % rxp, Color(0.84, 0.56, 0.10), GOLD)
		xp_pill.add_theme_font_size_override("font_size", 11)
		rew_vb.add_child(xp_pill)

		var rp_pill := LobbyKit.pill("+%d RP" % rrp, Color(0.10, 0.58, 0.86), Color(0.76, 0.98, 1.0))
		rp_pill.add_theme_font_size_override("font_size", 11)
		rew_vb.add_child(rp_pill)

		if claimed:
			var cl_b := LobbyKit.plate("✓ DIKLAIM", Color(0.16, 0.44, 0.30), 13, Vector2(118, 46))
			cl_b.disabled = true
			hb.add_child(cl_b)
		elif done:
			var mid_cap: String = mid
			var claim_b := LobbyKit.plate("KLAIM!", Color(0.14, 0.86, 0.48), 14, Vector2(118, 46))
			claim_b.pressed.connect(func():
				var rc: Node = get_node_or_null("/root/RankingClient")
				if rc != null and rc.has_method("claim_mission"):
					rc.claim_mission(mid_cap)
			)
			hb.add_child(claim_b)
		else:
			var pr_b := LobbyKit.plate("%d%%" % pct, Color(0.18, 0.28, 0.46), 13, Vector2(118, 46))
			pr_b.disabled = true
			hb.add_child(pr_b)
