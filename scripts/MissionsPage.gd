extends VBoxContainer
# MissionsPage.gd — Halaman mandiri Misi Harian (terpisah dari RankingPanel agar modular).

const UiTheme = preload("res://scripts/UiTheme.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)

signal back_requested

var _header_lbl: Label = null
var _status_lbl: Label = null
var _list_box: VBoxContainer = null
var _last_missions: Array = []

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

	var title_l := UiTheme.label("MISI HARIAN", 26, GOLD, 7)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)

	var sync_b := UiTheme.btn("🔄 REFRESH", Color(0.10, 0.56, 0.88), 15, Vector2(126, 44))
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if _status_lbl != null:
				_status_lbl.text = "Memperbarui misi harian dari server..."
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	)
	head.add_child(sync_b)

	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.08, 0.19, 0.94), Color(0.20, 0.88, 0.56, 0.72), 10))
	add_child(info_card)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 3)
	info_card.add_child(ivb)

	_header_lbl = UiTheme.label("Target Harian · Kumpulkan XP & RP", 15, GOLD, 4)
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ivb.add_child(_header_lbl)

	_status_lbl = UiTheme.label("Memuat daftar misi harian...", 12, Color(0.62, 0.96, 0.82), 2)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ivb.add_child(_status_lbl)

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

func refresh() -> void:
	_connect_client()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null:
		if "daily_missions" in rc and rc.daily_missions is Array:
			_last_missions = rc.daily_missions
		if _header_lbl != null:
			var dk: String = String(rc.day_key_wib) if ("day_key_wib" in rc) else ""
			var claim_n: int = int(rc.claimable_missions_count()) if rc.has_method("claimable_missions_count") else 0
			_header_lbl.text = "Misi Harian (%s) · Siap Klaim: %d" % [dk, claim_n]
		if rc.has_method("fetch_missions"):
			rc.fetch_missions()
	_render_list()

func _on_missions_loaded(ok: bool, missions: Array, day_key: String) -> void:
	_last_missions = missions
	var rc: Node = get_node_or_null("/root/RankingClient")
	var claim_n: int = int(rc.claimable_missions_count()) if (rc != null and rc.has_method("claimable_missions_count")) else 0
	if _header_lbl != null:
		_header_lbl.text = "Misi Harian (%s) · Siap Klaim: %d" % [day_key, claim_n]
	if _status_lbl != null:
		_status_lbl.text = "Daftar misi tersinkron ke server" if ok else "Menampilkan cache misi lokal"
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
