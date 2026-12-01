extends VBoxContainer
# MissionsPage.gd — Halaman mandiri Misi Harian bergaya Battle Pass / Milestone Track
# (tier milestone 1..5 + jalur progres horizontal + daftar misi harian yang menaikkan XP/RP).

const UiTheme = preload("res://scripts/UiTheme.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)

signal back_requested

var _header_lbl: Label = null
var _timer_lbl: Label = null
var _countdown_timer: Timer = null
var _status_lbl: Label = null
var _bp_bar: ProgressBar = null
var _bp_nodes_row: HBoxContainer = null
var _list_box: VBoxContainer = null
var _last_missions: Array = []

const BP_MILESTONES: Array = [
	{"step": 1, "xp_req": 100, "tag": "+XP"},
	{"step": 2, "xp_req": 250, "tag": "+RP"},
	{"step": 3, "xp_req": 450, "tag": "BOOST"},
	{"step": 4, "xp_req": 700, "tag": "ELITE"},
	{"step": 5, "xp_req": 1000, "tag": "MAX"},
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

func _panel_sb(bg: Color, border: Color, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(16)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(pad)
	return sb

func _build_ui() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	add_child(head)

	var back_b := UiTheme.btn("◀ Kembali", Color(0.22, 0.30, 0.46), 16, Vector2(134, 44))
	back_b.pressed.connect(func(): back_requested.emit())
	head.add_child(back_b)

	var title_l := UiTheme.label("PASS & MISI HARIAN", 26, GOLD, 7)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)

	var sync_b := UiTheme.btn("🔄 REFRESH", Color(0.10, 0.56, 0.88), 15, Vector2(126, 44))
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if _status_lbl != null:
				_status_lbl.text = "Memperbarui progres pass & misi harian..."
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	)
	head.add_child(sync_b)

	# Panel atas ala Battle Pass: level pass, bar progres horizontal, dan node 1..5
	var bp_card := PanelContainer.new()
	bp_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.06, 0.10, 0.26, 0.96), Color(GOLD.r, GOLD.g, GOLD.b, 0.82), 10))
	add_child(bp_card)

	var bp_vb := VBoxContainer.new()
	bp_vb.add_theme_constant_override("separation", 6)
	bp_card.add_child(bp_vb)

	var bp_top := HBoxContainer.new()
	bp_top.add_theme_constant_override("separation", 8)
	bp_vb.add_child(bp_top)

	_header_lbl = UiTheme.label("PASS LV.1 · MISI HARIAN · SIAP KLAIM: 0", 15, GOLD, 4)
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp_top.add_child(_header_lbl)

	_timer_lbl = UiTheme.label("⏳ ...", 13, Color(0.75, 0.94, 1.0), 3)
	bp_top.add_child(_timer_lbl)

	_countdown_timer = Timer.new()
	_countdown_timer.wait_time = 60.0
	_countdown_timer.autostart = true
	_countdown_timer.timeout.connect(_update_countdown_label)
	add_child(_countdown_timer)

	_bp_bar = ProgressBar.new()
	_bp_bar.min_value = 0.0
	_bp_bar.max_value = 100.0
	_bp_bar.value = 0.0
	_bp_bar.show_percentage = false
	_bp_bar.custom_minimum_size = Vector2(0, 12)
	var b_bg := StyleBoxFlat.new()
	b_bg.bg_color = Color(0.04, 0.08, 0.20, 0.95)
	b_bg.set_corner_radius_all(6)
	var b_fill := StyleBoxFlat.new()
	b_fill.bg_color = GOLD
	b_fill.set_corner_radius_all(6)
	_bp_bar.add_theme_stylebox_override("background", b_bg)
	_bp_bar.add_theme_stylebox_override("fill", b_fill)
	bp_vb.add_child(_bp_bar)

	_bp_nodes_row = HBoxContainer.new()
	_bp_nodes_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bp_nodes_row.add_theme_constant_override("separation", 8)
	bp_vb.add_child(_bp_nodes_row)

	_status_lbl = UiTheme.label("Selesaikan misi harian untuk menaikkan progres Pass & klaim hadiah.", 12, Color(0.62, 0.96, 0.82), 2)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bp_vb.add_child(_status_lbl)

	var list_card := PanelContainer.new()
	list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.95), Color(0.24, 0.46, 0.76, 0.65), 10))
	add_child(list_card)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)

func _refresh_bp_track(xp: int, claim_n: int, dk: String) -> void:
	var lv_n: int = 1
	var max_xp: int = 1000
	var cur_step: int = 1
	for i in range(BP_MILESTONES.size()):
		var m_row: Dictionary = BP_MILESTONES[i]
		if xp >= int(m_row["xp_req"]):
			cur_step = mini(5, int(m_row["step"]) + 1)

	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("get_player_level"):
		lv_n = int(rc.get_player_level())

	if _header_lbl != null:
		var day_part: String = (" (%s)" % dk) if dk != "" else ""
		_header_lbl.text = "PASS LV.%d · TIER %d/5%s · SIAP KLAIM: %d" % [lv_n, cur_step, day_part, claim_n]
	_update_countdown_label()

	if _bp_bar != null:
		_bp_bar.value = clampf((float(xp) / float(max_xp)) * 100.0, 0.0, 100.0)

	if _bp_nodes_row != null:
		for ch in _bp_nodes_row.get_children():
			ch.queue_free()
		for m_row in BP_MILESTONES:
			var stp: int = int(m_row["step"])
			var req_xp: int = int(m_row["xp_req"])
			var unlocked: bool = xp >= req_xp
			var pill_bg: Color = Color(0.95, 0.68, 0.10, 0.96) if unlocked else Color(0.08, 0.16, 0.34, 0.90)
			var pill_fg: Color = Color(0.08, 0.06, 0.02) if unlocked else Color(0.75, 0.86, 1.0)
			var node_b := PanelContainer.new()
			node_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sb := StyleBoxFlat.new()
			sb.bg_color = pill_bg
			sb.set_corner_radius_all(10)
			sb.border_color = GOLD if unlocked else Color(0.28, 0.44, 0.72, 0.65)
			sb.set_border_width_all(2)
			sb.set_content_margin_all(4)
			node_b.add_theme_stylebox_override("panel", sb)
			_bp_nodes_row.add_child(node_b)

			var n_lbl := UiTheme.label("%d · %s" % [stp, String(m_row["tag"])], 12, pill_fg, 2)
			node_b.add_child(n_lbl)

func refresh() -> void:
	_connect_client()
	var rc: Node = get_node_or_null("/root/RankingClient")
	var xp: int = 0
	var dk: String = ""
	var claim_n: int = 0
	if rc != null:
		if "daily_missions" in rc and rc.daily_missions is Array:
			_last_missions = rc.daily_missions
		if "local_xp" in rc:
			xp = int(rc.local_xp)
		if "day_key_wib" in rc:
			dk = String(rc.day_key_wib)
		if rc.has_method("claimable_missions_count"):
			claim_n = int(rc.claimable_missions_count())
		if rc.has_method("fetch_missions"):
			rc.fetch_missions()
	_refresh_bp_track(xp, claim_n, dk)
	_render_list()

func _on_missions_loaded(ok: bool, missions: Array, day_key: String) -> void:
	_last_missions = missions
	var rc: Node = get_node_or_null("/root/RankingClient")
	var xp: int = int(rc.local_xp) if (rc != null and "local_xp" in rc) else 0
	var claim_n: int = int(rc.claimable_missions_count()) if (rc != null and rc.has_method("claimable_missions_count")) else 0
	_refresh_bp_track(xp, claim_n, day_key)
	if _status_lbl != null:
		_status_lbl.text = "Misi Harian tersinkron ke server" if ok else "Menampilkan cache misi lokal"
	_render_list()

func _on_mission_claimed(ok: bool, mission_id: String, rxp: int, rrp: int) -> void:
	if _status_lbl != null:
		_status_lbl.text = ("Hadiah misi %s diklaim (+%d XP, +%d RP)!" % [mission_id, rxp, rrp]) if ok else "Gagal mengklaim hadiah misi"
	refresh()

func _render_list() -> void:
	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()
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

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_col: Color = Color(0.20, 0.88, 0.56, 0.85) if done else Color(NEON.r, NEON.g, NEON.b, 0.55)
		card.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.11, 0.24, 0.92), b_col, 8))
		_list_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		hb.add_child(vb)

		var tl := UiTheme.label(title, 14, Color(1, 1, 1), 4)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)

		var pl := UiTheme.label("Progres: %d/%d  ·  Hadiah Pass: +%d XP, +%d RP" % [prog, tgt, rxp, rrp], 12, GOLD, 3)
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

func _update_countdown_label() -> void:
	if _timer_lbl == null:
		return
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("season_remaining_text"):
		var rem_s: String = String(rc.season_remaining_text())
		_timer_lbl.text = ("⏳ %s" % rem_s) if rem_s != "" else ""
	else:
		_timer_lbl.text = ""
