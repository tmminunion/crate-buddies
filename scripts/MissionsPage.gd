extends VBoxContainer
# MissionsPage.gd — Halaman Battle Pass & Misi Harian bergaya Futuristic Cyber-Esports:
# - Header: tombol KEMBALI neon + pita BATTLE PASS & MISI bermahkota emas + pill countdown + REFRESH
# - Atas: Track horizontal SEASON BATTLE PASS (kartu Level emas kiri + panah < > + 8 kartu tier chamfered dengan lencana oktagon berpendar & pointer emas pada tier aktif)
# - Bawah: Panel MISI HARIAN AKTIF dengan tab atas neon, baris misi lebar berikon neon, progress bar cyan bercahaya, chip koin XP/RP, & tombol KLAIM

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const CyberPageKit = preload("res://scripts/CyberPageKit.gd")

const NEON: Color = Color(0.16, 0.88, 1.0)
const AQUA: Color = Color(0.18, 0.98, 0.92)
const GOLD: Color = Color(1.0, 0.80, 0.16)
const EMERALD: Color = Color(0.18, 0.96, 0.62)
const MAGENTA: Color = Color(0.86, 0.24, 1.0)
const CRIMSON: Color = Color(0.98, 0.28, 0.42)

signal back_requested

var _daily_reset_lbl: Label = null
var _claim_all_btn: Button = null
var _pass_lv_lbl: Label = null
var _pass_xp_lbl: Label = null
var _bp_bar: ProgressBar = null
var _timer_lbl: Label = null
var _bp_scroll: ScrollContainer = null
var _bp_nodes_row: HBoxContainer = null
var _missions_hdr_lbl: Label = null
var _missions_reset_lbl: Label = null
var _status_lbl: Label = null
var _list_box: VBoxContainer = null
var _countdown_timer: Timer = null
var _last_missions: Array = []
var _claiming_all: bool = false

const BP_TIER_STYLE: Array = [
	{"kind": "star",   "tag": "2x XP",    "col": Color(0.20, 0.86, 1.0)},
	{"kind": "tri",    "tag": "3x RP",    "col": Color(0.18, 0.96, 0.60)},
	{"kind": "star",   "tag": "3x KLAIM", "col": Color(1.0, 0.80, 0.16)},
	{"kind": "shield", "tag": "3x VP",    "col": Color(0.96, 0.50, 0.14)},
	{"kind": "star",   "tag": "ELITE",    "col": Color(0.98, 0.26, 0.42)},
	{"kind": "gem",    "tag": "5x KLAIM", "col": Color(0.22, 0.88, 1.0)},
	{"kind": "gem",    "tag": "5x VP",    "col": Color(0.76, 0.34, 1.0)},
	{"kind": "crown",  "tag": "10x KLAIM","col": Color(1.0, 0.82, 0.18)},
]


# ---------------------------------------------------------------- Lencana Oktagon Neon (Tier & Misi)
class CyberEmblem extends Control:
	var kind: String = "star"
	var accent: Color = Color(0.18, 0.88, 1.0)
	var lit: bool = true

	func _init(k: String, col: Color, is_lit: bool = true, sz: Vector2 = Vector2(54, 54)) -> void:
		kind = k
		accent = col
		lit = is_lit
		custom_minimum_size = sz
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		var col: Color = accent if lit else accent.darkened(0.35)
		# Aura cahaya luar
		if lit:
			draw_circle(c, r * 1.18, Color(col.r, col.g, col.b, 0.18))
			draw_circle(c, r * 0.92, Color(col.r, col.g, col.b, 0.26))
		# Poligon oktagon
		var oct := PackedVector2Array()
		for i in range(8):
			var a: float = deg_to_rad(45.0 * float(i) + 22.5)
			oct.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(oct, Color(col.r * 0.28, col.g * 0.28, col.b * 0.34, 0.96))
		var loop := oct.duplicate(); loop.append(oct[0])
		draw_polyline(loop, col.lightened(0.25) if lit else col, 2.8, true)

		# Ikon vektor di tengah
		var ic: Color = Color(1.0, 0.98, 0.92) if lit else Color(0.76, 0.82, 0.92)
		var ir: float = r * 0.52
		if kind == "star":
			var pts := PackedVector2Array()
			for i in range(10):
				var ang: float = -PI * 0.5 + float(i) * PI / 5.0
				var rr: float = ir if (i % 2 == 0) else ir * 0.44
				pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
			draw_colored_polygon(pts, ic)
		elif kind == "tri":
			var pts := PackedVector2Array([
				c + Vector2(0, -ir),
				c + Vector2(ir * 0.92, ir * 0.78),
				c + Vector2(-ir * 0.92, ir * 0.78),
			])
			draw_colored_polygon(pts, ic)
		elif kind == "gem":
			var pts := PackedVector2Array([
				c + Vector2(0, -ir),
				c + Vector2(ir * 0.82, 0),
				c + Vector2(0, ir),
				c + Vector2(-ir * 0.82, 0),
			])
			draw_colored_polygon(pts, ic)
		elif kind == "crown":
			var pts := PackedVector2Array([
				c + Vector2(-ir * 0.88, ir * 0.65),
				c + Vector2(-ir * 0.95, -ir * 0.48),
				c + Vector2(-ir * 0.38, ir * 0.08),
				c + Vector2(0, -ir * 0.80),
				c + Vector2(ir * 0.38, ir * 0.08),
				c + Vector2(ir * 0.95, -ir * 0.48),
				c + Vector2(ir * 0.88, ir * 0.65),
			])
			draw_colored_polygon(pts, ic)
		elif kind == "spark":
			var pts := PackedVector2Array([
				c + Vector2(0, -ir),
				c + Vector2(ir * 0.32, -ir * 0.32),
				c + Vector2(ir, 0),
				c + Vector2(ir * 0.32, ir * 0.32),
				c + Vector2(0, ir),
				c + Vector2(-ir * 0.32, ir * 0.32),
				c + Vector2(-ir, 0),
				c + Vector2(-ir * 0.32, -ir * 0.32),
			])
			draw_colored_polygon(pts, ic)
		else:
			# Shield / checklist
			draw_rect(Rect2(c - Vector2(ir * 0.68, ir * 0.68), Vector2(ir * 1.36, ir * 1.36)), Color(col.r, col.g, col.b, 0.35), true)
			draw_rect(Rect2(c - Vector2(ir * 0.68, ir * 0.68), Vector2(ir * 1.36, ir * 1.36)), ic, false, 2.2)
			draw_line(c + Vector2(-ir * 0.34, 0), c + Vector2(-ir * 0.05, ir * 0.32), ic, 2.4, true)
			draw_line(c + Vector2(-ir * 0.05, ir * 0.32), c + Vector2(ir * 0.40, -ir * 0.28), ic, 2.4, true)


# ---------------------------------------------------------------- Kartu Tier Chamfered dengan Pointer Emas
class TierCardFrame extends PanelContainer:
	var accent: Color = Color(0.18, 0.88, 1.0)
	var is_active: bool = false
	var is_passed: bool = false

	func _init(col: Color, active_flag: bool, passed_flag: bool) -> void:
		accent = col
		is_active = active_flag
		is_passed = passed_flag
		custom_minimum_size = Vector2(114, 152)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 8; empty.content_margin_right = 8
		empty.content_margin_top = 12; empty.content_margin_bottom = 8
		add_theme_stylebox_override("panel", empty)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var cut: float = 12.0
		var top_pad: float = 6.0
		var poly := PackedVector2Array([
			Vector2(cut, top_pad),
			Vector2(w - cut, top_pad),
			Vector2(w - 2.0, top_pad + cut),
			Vector2(w - 2.0, h - cut - 2.0),
			Vector2(w - cut, h - 2.0),
			Vector2(cut, h - 2.0),
			Vector2(2.0, h - cut - 2.0),
			Vector2(2.0, top_pad + cut),
		])
		var bg: Color = Color(0.28, 0.20, 0.04, 0.94) if is_active else (Color(0.05, 0.14, 0.26, 0.90) if is_passed else Color(0.03, 0.08, 0.19, 0.86))
		draw_colored_polygon(poly, bg)
		# Efek cahaya radial halus di dalam kartu aktif
		if is_active:
			draw_circle(Vector2(w * 0.5, h * 0.48), w * 0.44, Color(1.0, 0.82, 0.20, 0.18))
		var bd: Color = Color(1.0, 0.84, 0.22) if is_active else (Color(accent.r, accent.g, accent.b, 0.78) if is_passed else Color(0.26, 0.44, 0.72, 0.60))
		var loop := poly.duplicate(); loop.append(poly[0])
		if is_active:
			draw_polyline(loop, Color(1.0, 0.80, 0.16, 0.35), 7.0, true)
		draw_polyline(loop, bd, 3.0 if is_active else 2.0, true)
		# Segitiga pointer emas di atas kartu aktif
		if is_active:
			var ptr := PackedVector2Array([
				Vector2(w * 0.5 - 8.0, 0.0),
				Vector2(w * 0.5 + 8.0, 0.0),
				Vector2(w * 0.5, 9.0),
			])
			draw_colored_polygon(ptr, Color(1.0, 0.88, 0.26))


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
	# 1. HEADER BAR FUTURISTIK (KEMBALI · PITA BATTLE PASS & MISI · RESET TIMER · REFRESH)
	_daily_reset_lbl = LobbyKit.pill("⏱ Reset: --j --m", Color(0.06, 0.16, 0.34), Color(0.86, 0.97, 1.0))
	_claim_all_btn = LobbyKit.plate("KLAIM SEMUA", EMERALD, 13, Vector2(138, 44))
	_claim_all_btn.visible = false
	_claim_all_btn.pressed.connect(_on_claim_all_pressed)

	var sync_b := LobbyKit.plate("⟳ REFRESH", NEON, 14, Vector2(118, 44))
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if _status_lbl != null:
				_status_lbl.text = "Menyinkronkan Pass & Misi..."
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	)

	var head := CyberPageKit.page_header(
		"♛ BATTLE PASS & MISI",
		"SELESAIKAN MISI, DAPATKAN HADIAH MENARIK!",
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

	# 2. TRACK SEASON BATTLE PASS (Panel Kaca Emas/Neon + Panah < > + 8 Kartu Tier)
	var bp_card := CyberPageKit.CyberGlassPanel.new(NEON, 10, 14, 0.42, 0.80)
	add_child(bp_card)

	var bp_hb := HBoxContainer.new()
	bp_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp_hb.add_theme_constant_override("separation", 8)
	bp_card.add_child(bp_hb)

	# Panah Kiri Track
	var arr_l := LobbyKit.plate("◀", NEON, 16, Vector2(34, 146))
	arr_l.pressed.connect(func():
		if _bp_scroll != null:
			_bp_scroll.scroll_horizontal = maxi(0, _bp_scroll.scroll_horizontal - 240)
	)
	bp_hb.add_child(arr_l)

	# Kartu Level Emas Kiri (SEASON BATTLE PASS · Lv. XX · XP Bar)
	var lv_box := CyberPageKit.CyberGlassPanel.new(GOLD, 12, 16, 0.65, 0.90)
	lv_box.custom_minimum_size = Vector2(226, 152)
	bp_hb.add_child(lv_box)

	var lv_vb := VBoxContainer.new()
	lv_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	lv_vb.add_theme_constant_override("separation", 4)
	lv_box.add_child(lv_vb)

	var bp_tag := UiTheme.label("♛ SEASON BATTLE PASS", 12, Color(1.0, 0.92, 0.68), 4)
	LobbyKit.slant(bp_tag)
	lv_vb.add_child(bp_tag)

	_pass_lv_lbl = UiTheme.label("Lv. 1", 36, Color(1.0, 0.94, 0.72), 8)
	LobbyKit.slant(_pass_lv_lbl)
	lv_vb.add_child(_pass_lv_lbl)

	_bp_bar = CyberPageKit.cyber_bar(12.0, GOLD)
	lv_vb.add_child(_bp_bar)

	_pass_xp_lbl = UiTheme.label("0 / 100 XP (0%)", 12, Color(0.96, 0.98, 1.0), 3)
	lv_vb.add_child(_pass_xp_lbl)

	_timer_lbl = UiTheme.label("♛ Season Pass Aktif", 11, GOLD, 3)
	lv_vb.add_child(_timer_lbl)

	# Scrollbar Horizontal 8 Kartu Tier Battle Pass
	_bp_scroll = ScrollContainer.new()
	_bp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bp_scroll.custom_minimum_size = Vector2(0, 154)
	_bp_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	bp_hb.add_child(_bp_scroll)

	_bp_nodes_row = HBoxContainer.new()
	_bp_nodes_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bp_nodes_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bp_nodes_row.add_theme_constant_override("separation", 6)
	_bp_scroll.add_child(_bp_nodes_row)

	# Panah Kanan Track
	var arr_r := LobbyKit.plate("▶", MAGENTA, 16, Vector2(34, 146))
	arr_r.pressed.connect(func():
		if _bp_scroll != null:
			_bp_scroll.scroll_horizontal += 240
	)
	bp_hb.add_child(arr_r)

	# 3. PANEL MISI HARIAN AKTIF (Bingkai Kaca Neon Cyan-Biru Penuh Bawah)
	var list_card := CyberPageKit.CyberGlassPanel.new(NEON, 12, 16, 0.45, 0.78)
	list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(list_card)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 10)
	list_card.add_child(list_vb)

	# Header Tab MISI HARIAN AKTIF + Timer + Status Sync
	var m_hdr := HBoxContainer.new()
	m_hdr.add_theme_constant_override("separation", 10)
	m_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	list_vb.add_child(m_hdr)

	var tab_pn := PanelContainer.new()
	tab_pn.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.06, 0.24, 0.56, 0.94), 10, NEON, 2, 0.55, 8))
	m_hdr.add_child(tab_pn)
	_missions_hdr_lbl = UiTheme.label("📋 MISI HARIAN AKTIF", 17, Color(1, 1, 1), 5)
	LobbyKit.slant(_missions_hdr_lbl)
	tab_pn.add_child(_missions_hdr_lbl)

	_missions_reset_lbl = LobbyKit.pill("⏱ SELESAI DALAM: --j --m", Color(0.05, 0.14, 0.30), Color(0.84, 0.96, 1.0))
	m_hdr.add_child(_missions_reset_lbl)

	var sp_hdr := Control.new()
	sp_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_hdr.add_child(sp_hdr)

	_status_lbl = UiTheme.label("Selesaikan misi untuk naikkan Level Pass & RP!", 12, Color(0.68, 0.98, 0.86), 3)
	m_hdr.add_child(_status_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 10)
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
		return {"kind": "star", "col": GOLD}
	if s.contains("destroy") or s.contains("markas") or s.contains("boss") or s.contains("obj"):
		return {"kind": "shield", "col": Color(1.0, 0.68, 0.16)}
	if s.contains("elim") or s.contains("kill") or s.contains("kalah") or s.contains("unit"):
		return {"kind": "spark", "col": NEON}
	return {"kind": "gem", "col": MAGENTA}

func _update_timers() -> void:
	var wib_sec: int = int(Time.get_unix_time_from_system()) + 7 * 3600
	var sec_in_day: int = posmod(wib_sec, 86400)
	var rem_s: int = maxi(0, 86400 - sec_in_day)
	var hrs: int = rem_s / 3600
	var mins: int = (rem_s % 3600) / 60
	if _daily_reset_lbl != null:
		_daily_reset_lbl.text = "⏱ Reset dalam: %dj %02dm" % [hrs, mins]
	if _missions_reset_lbl != null:
		_missions_reset_lbl.text = "⏱ SELESAI DALAM: %dj %02dm" % [hrs, mins]

	if _timer_lbl != null:
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null and rc.has_method("season_remaining_text"):
			var s_rem: String = String(rc.season_remaining_text())
			_timer_lbl.text = ("♛ Season: %s" % s_rem) if s_rem != "" else "♛ Super Pass Aktif"
		else:
			_timer_lbl.text = "♛ Super Pass Aktif"

func _refresh_bp_track(xp: int) -> void:
	var lp: Dictionary = _level_progress_from_xp(xp)
	var lv_n: int = int(lp["level"])
	var in_lv: int = int(lp["in_lv"])
	var req_lv: int = maxi(1, int(lp["req"]))
	var pct_lv: int = clampi(int(round(float(in_lv) * 100.0 / float(req_lv))), 0, 100)

	if _pass_lv_lbl != null:
		_pass_lv_lbl.text = "Lv. %d" % lv_n
	if _pass_xp_lbl != null:
		_pass_xp_lbl.text = "%d / %d XP (%d%%)" % [in_lv, req_lv, pct_lv]
	if _bp_bar != null:
		_bp_bar.value = float(pct_lv)
	_update_timers()

	if _bp_nodes_row == null:
		return
	for ch in _bp_nodes_row.get_children():
		ch.queue_free()

	# Tampilkan 8 tier berurutan dengan tier aktif berada di slot ke-3 (atau awal jika lv <= 2)
	var start_lv: int = maxi(1, lv_n - 2)
	for offset in range(8):
		var t_lv: int = start_lv + offset
		var st_d: Dictionary = BP_TIER_STYLE[(t_lv - 1) % BP_TIER_STYLE.size()]
		var t_col: Color = st_d["col"]
		var passed: bool = lv_n > t_lv
		var is_cur: bool = (lv_n == t_lv)

		var t_card := TierCardFrame.new(t_col, is_cur, passed)
		_bp_nodes_row.add_child(t_card)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.add_theme_constant_override("separation", 4)
		t_card.add_child(tvb)

		var t_hdr := UiTheme.label("TIER %d" % t_lv, 11, GOLD if is_cur else (Color(0.92, 0.98, 1.0) if passed else Color(0.68, 0.80, 0.96)), 3)
		LobbyKit.slant(t_hdr)
		tvb.add_child(t_hdr)

		tvb.add_child(CyberEmblem.new(String(st_d["kind"]), GOLD if is_cur else t_col, is_cur or passed, Vector2(54, 54)))
		tvb.add_child(UiTheme.label(String(st_d["tag"]), 11, Color(1, 1, 1) if (is_cur or passed) else Color(0.66, 0.78, 0.94), 3))

		var st_txt: String = "✓ AKTIF" if is_cur else ("✓ KLAIM" if passed else "🔒 Lv.%d" % t_lv)
		var st_bg: Color = Color(0.08, 0.44, 0.96) if is_cur else (Color(0.84, 0.56, 0.08) if passed else Color(0.10, 0.18, 0.34))
		var st_fg: Color = Color(1, 1, 1) if (is_cur or passed) else Color(0.70, 0.82, 0.96)
		var p_wrap := CenterContainer.new()
		var p_lbl := LobbyKit.pill(st_txt, st_bg, st_fg)
		p_lbl.custom_minimum_size = Vector2(84, 24)
		p_lbl.add_theme_font_size_override("font_size", 11)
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
		_status_lbl.text = "✓ Misi tersinkron ke server" if ok else "Mode offline · cache misi lokal"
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
		_missions_hdr_lbl.text = "📋 MISI HARIAN AKTIF (%d/%d)" % [done_n, total_n]
	if _claim_all_btn != null:
		_claim_all_btn.visible = ready_n > 0
		_claim_all_btn.text = "✓ KLAIM SEMUA (%d)" % ready_n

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
		var b_col: Color = EMERALD if (done and not claimed) else (Color(0.22, 0.62, 0.86, 0.65) if claimed else Color(vcol.r, vcol.g, vcol.b, 0.72))
		var c_bg: Color = Color(0.04, 0.14, 0.28, 0.88) if (done and not claimed) else Color(0.03, 0.09, 0.21, 0.84)
		card.add_theme_stylebox_override("panel", LobbyKit.neon_box(c_bg, 14, b_col, 2, 0.45 if (done and not claimed) else 0.22, 10))
		_list_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hb)

		# Kiri: Lencana Oktagon Kategori Neon
		hb.add_child(CyberEmblem.new(String(vis["kind"]), vcol, true, Vector2(54, 54)))

		# Tengah: Judul Misi + Progress Bar Aqua-Cyan Panjang
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		hb.add_child(vb)

		var tl := UiTheme.label(title, 16, Color(1, 1, 1), 4)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)

		var m_bar := CyberPageKit.cyber_bar(14.0, AQUA if done else NEON)
		m_bar.max_value = float(tgt)
		m_bar.value = float(mini(prog, tgt))
		vb.add_child(m_bar)

		# Status SELESAI ✓ (hijau neon miring) atau progress X/Y
		var st_lbl := UiTheme.label("SELESAI ✓" if done else ("%d / %d" % [prog, tgt]), 15, EMERALD if done else GOLD, 4)
		st_lbl.custom_minimum_size = Vector2(92, 0)
		LobbyKit.slant(st_lbl)
		hb.add_child(st_lbl)

		# Chip Hadiah Koin Bintang Emas (+XP / +RP)
		var rew_pn := PanelContainer.new()
		rew_pn.custom_minimum_size = Vector2(134, 46)
		rew_pn.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.05, 0.13, 0.28, 0.92), 12, Color(NEON.r, NEON.g, NEON.b, 0.72), 2, 0.24, 6))
		hb.add_child(rew_pn)
		var rew_hb := HBoxContainer.new()
		rew_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		rew_hb.add_theme_constant_override("separation", 6)
		rew_pn.add_child(rew_hb)
		rew_hb.add_child(CyberEmblem.new("star", GOLD, true, Vector2(30, 30)))
		var rew_tv := VBoxContainer.new()
		rew_tv.alignment = BoxContainer.ALIGNMENT_CENTER
		rew_tv.add_theme_constant_override("separation", 0)
		rew_hb.add_child(rew_tv)
		rew_tv.add_child(UiTheme.label("+%d XP" % rxp, 13, Color(1, 1, 1), 3))
		rew_tv.add_child(UiTheme.label("+%d RP" % rrp, 10, Color(0.56, 0.92, 1.0), 2))

		# Kanan: Tombol Pelat KLAIM
		if claimed:
			var cl_b := LobbyKit.plate("✓ KLAIM", Color(0.14, 0.24, 0.38), 14, Vector2(116, 46))
			cl_b.disabled = true
			hb.add_child(cl_b)
		elif done:
			var mid_cap: String = mid
			var claim_b := LobbyKit.plate("✓ KLAIM", EMERALD, 14, Vector2(116, 46))
			claim_b.pressed.connect(func():
				var rc: Node = get_node_or_null("/root/RankingClient")
				if rc != null and rc.has_method("claim_mission"):
					rc.claim_mission(mid_cap)
			)
			hb.add_child(claim_b)
		else:
			var pr_b := LobbyKit.plate("%d%%" % pct, Color(0.16, 0.24, 0.40), 14, Vector2(116, 46))
			pr_b.disabled = true
			hb.add_child(pr_b)
