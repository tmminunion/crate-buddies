extends VBoxContainer
# SeasonProgressPage.gd — Halaman Progres Season & Rank bergaya tangga bertingkat (seperti CODM):
# posisi saat ini, target kenaikan berikutnya, dan trek 7 rank utama (dengan sub-rank C/B/A).

const UiTheme = preload("res://scripts/UiTheme.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)

signal back_requested

var _season_lbl: Label = null
var _tier_lbl: Label = null
var _next_lbl: Label = null
var _bar: ProgressBar = null
var _ladder_row: HBoxContainer = null
var _sub_box: VBoxContainer = null

const MAJOR_TIERS: Array = [
	{"key": "Rookie", "title": "ROOKIE", "ico": "🌱", "col": Color(0.72, 0.48, 0.30), "sub_mins": [0, 25, 60]},
	{"key": "Veteran", "title": "VETERAN", "ico": "🛡️", "col": Color(0.68, 0.74, 0.82), "sub_mins": [120, 200, 300]},
	{"key": "Elite", "title": "ELITE", "ico": "🔥", "col": Color(0.95, 0.78, 0.26), "sub_mins": [420, 560, 700]},
	{"key": "Pro", "title": "PRO", "ico": "💎", "col": Color(0.22, 0.86, 0.88), "sub_mins": [850, 1000, 1150]},
	{"key": "Master", "title": "MASTER", "ico": "⚔️", "col": Color(0.66, 0.38, 0.96), "sub_mins": [1300, 1450, 1600]},
	{"key": "Grand Master", "title": "GRAND MASTER", "ico": "🔱", "col": Color(1.0, 0.62, 0.14), "sub_mins": [1750, 1900, 2050]},
	{"key": "Legendary", "title": "LEGENDARY", "ico": "👑", "col": Color(1.0, 0.24, 0.34), "sub_mins": [2200]},
]

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()
	refresh()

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

	var title_l := UiTheme.label("ROAD TO LEGENDARY", 26, GOLD, 7)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)

	# Kartu ringkasan posisi saat ini & target naik berikutnya
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.08, 0.19, 0.95), Color(NEON.r, NEON.g, NEON.b, 0.78), 10))
	add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 8)
	vb.add_child(top_line)

	_season_lbl = UiTheme.label("Season: S1-2026", 13, GOLD, 3)
	_season_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_season_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(_season_lbl)

	_next_lbl = UiTheme.label("Naik ke: ...", 13, Color(0.32, 0.96, 0.68), 3)
	top_line.add_child(_next_lbl)

	_tier_lbl = UiTheme.label("🌱 Rookie C · 100 RP · Lv.1", 16, Color(1, 1, 1), 4)
	_tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(_tier_lbl)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.12, 0.25, 0.95)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.18, 0.90, 0.62, 0.95)
	fill.set_corner_radius_all(6)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	vb.add_child(_bar)

	# Trek 7 Rank Utama bertingkat (ala CODM ladder)
	var track_card := PanelContainer.new()
	track_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.95), Color(0.28, 0.52, 0.86, 0.72), 10))
	add_child(track_card)

	var track_vb := VBoxContainer.new()
	track_vb.add_theme_constant_override("separation", 6)
	track_card.add_child(track_vb)

	var track_title := UiTheme.label("JALUR 7 RANK (POSISI KAMU & TUJUAN NAIK)", 13, GOLD, 3)
	track_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	track_vb.add_child(track_title)

	var sc_h := ScrollContainer.new()
	sc_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_h.custom_minimum_size = Vector2(0, 118)
	sc_h.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	track_vb.add_child(sc_h)

	_ladder_row = HBoxContainer.new()
	_ladder_row.alignment = BoxContainer.ALIGNMENT_END
	_ladder_row.add_theme_constant_override("separation", 8)
	sc_h.add_child(_ladder_row)

	# Rincian Sub-Rank C -> B -> A pada rank utama saat ini
	var sub_card := PanelContainer.new()
	sub_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.95), Color(0.24, 0.46, 0.76, 0.60), 10))
	add_child(sub_card)

	var sc_v := ScrollContainer.new()
	sc_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_card.add_child(sc_v)

	_sub_box = VBoxContainer.new()
	_sub_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_box.add_theme_constant_override("separation", 6)
	sc_v.add_child(_sub_box)

func _major_index_for_rp(rp: int) -> int:
	var idx: int = 0
	for i in range(MAJOR_TIERS.size()):
		var t: Dictionary = MAJOR_TIERS[i]
		var subs: Array = t["sub_mins"]
		if rp >= int(subs[0]):
			idx = i
	return idx

func refresh() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	var rp: int = 100
	var xp: int = 0
	var tier_s: String = "Rookie C"
	var season_s: String = "S1-2026"
	var lv_n: int = 1
	if rc != null:
		if "rank_points" in rc:
			rp = int(rc.rank_points)
		if "local_xp" in rc:
			xp = int(rc.local_xp)
		if "tier" in rc and String(rc.tier) != "":
			tier_s = String(rc.tier)
		if "active_season" in rc and String(rc.active_season) != "":
			season_s = String(rc.active_season)
		if rc.has_method("get_player_level"):
			lv_n = int(rc.get_player_level())

	var cur_major_idx: int = _major_index_for_rp(rp)
	var next_target_text: String = "👑 PUNCAK LEGENDARY"
	var ratio_val: float = 1.0

	if rc != null and rc.has_method("next_tier_info"):
		var nti: Dictionary = rc.next_tier_info(rp)
		ratio_val = float(nti.get("ratio", 0.0))
		if not bool(nti.get("is_max", false)):
			var nt: String = String(nti.get("next_tier", ""))
			var rem: int = int(nti.get("remaining_rp", 0))
			var nb: String = str(rc.tier_badge(nt)) + " " if rc.has_method("tier_badge") else ""
			next_target_text = "Naik ke %s%s (+%d RP)" % [nb, nt, rem]

	if _season_lbl != null:
		var rem_t: String = String(rc.season_remaining_text()) if (rc != null and rc.has_method("season_remaining_text")) else ""
		_season_lbl.text = ("Season: %s  ·  ⏳ %s" % [season_s, rem_t]) if rem_t != "" else ("Season: %s" % season_s)
	if _next_lbl != null:
		_next_lbl.text = next_target_text
	if _bar != null:
		_bar.value = ratio_val * 100.0

	var badge_s: String = str(rc.tier_badge(tier_s)) if (rc != null and rc.has_method("tier_badge")) else "🌱"
	if _tier_lbl != null:
		_tier_lbl.text = "Posisi: %s %s  ·  %d RP  ·  Lv.%d (%d XP)" % [badge_s, tier_s, rp, lv_n, xp]

	# Render tangga 7 rank utama naik ke kanan (ala tampilan tangga CODM)
	if _ladder_row != null:
		for ch in _ladder_row.get_children():
			ch.queue_free()
		for i in range(MAJOR_TIERS.size()):
			var td: Dictionary = MAJOR_TIERS[i]
			var subs: Array = td["sub_mins"]
			var base_rp: int = int(subs[0])
			var is_cur: bool = (i == cur_major_idx)
			var is_next: bool = (i == cur_major_idx + 1)
			var unlocked: bool = rp >= base_rp
			var t_col: Color = td["col"]

			var step_wrap := VBoxContainer.new()
			step_wrap.alignment = BoxContainer.ALIGNMENT_END
			step_wrap.add_theme_constant_override("separation", 2)
			_ladder_row.add_child(step_wrap)

			var marker_txt: String = "POSISI" if is_cur else ("TUJUAN" if is_next else ("✓" if unlocked else "%d" % base_rp))
			var marker_col: Color = GOLD if is_cur else (Color(0.32, 0.96, 0.68) if is_next else (Color(0.55, 0.85, 0.68) if unlocked else Color(0.55, 0.64, 0.78)))
			var top_tag := UiTheme.label(marker_txt, 10, marker_col, 2)
			step_wrap.add_child(top_tag)

			var box := PanelContainer.new()
			var step_h: int = 58 + i * 7
			box.custom_minimum_size = Vector2(96, step_h)
			var bg_c: Color = Color(t_col.r * 0.25, t_col.g * 0.25, t_col.b * 0.35, 0.96) if (is_cur or unlocked) else Color(0.05, 0.09, 0.18, 0.85)
			var bd_c: Color = GOLD if is_cur else (Color(0.32, 0.96, 0.68) if is_next else (t_col if unlocked else Color(0.28, 0.36, 0.50, 0.5)))
			box.add_theme_stylebox_override("panel", _panel_sb(bg_c, bd_c, 6))
			step_wrap.add_child(box)

			var ivb := VBoxContainer.new()
			ivb.alignment = BoxContainer.ALIGNMENT_CENTER
			ivb.add_theme_constant_override("separation", 2)
			box.add_child(ivb)

			ivb.add_child(UiTheme.label(String(td["ico"]), 18, Color(1, 1, 1), 2))
			ivb.add_child(UiTheme.label(String(td["title"]), 11, GOLD if is_cur else Color(1, 1, 1), 3))

	# Render rincian sub-rank (C -> B -> A) pada rank utama aktif saat ini
	if _sub_box != null:
		for ch in _sub_box.get_children():
			ch.queue_free()
		var cur_td: Dictionary = MAJOR_TIERS[cur_major_idx]
		var cur_subs: Array = cur_td["sub_mins"]
		var labels: Array = ["C", "B", "A"] if cur_subs.size() == 3 else ["PEAK"]
		var hdr := UiTheme.label("SUB-RANK %s (%s)" % [String(cur_td["title"]), String(cur_td["ico"])], 13, GOLD, 3)
		hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_sub_box.add_child(hdr)

		for s_i in range(cur_subs.size()):
			var req_rp: int = int(cur_subs[s_i])
			var sub_label: String = ("%s %s" % [String(cur_td["key"]), String(labels[s_i])]) if cur_subs.size() == 3 else "Legendary"
			var is_exact: bool = (sub_label == tier_s)
			var done_sub: bool = rp >= req_rp

			var row_c := PanelContainer.new()
			row_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_c.add_theme_stylebox_override("panel", _panel_sb(
				Color(0.09, 0.18, 0.34, 0.96) if is_exact else Color(0.04, 0.09, 0.20, 0.88),
				GOLD if is_exact else (Color(0.20, 0.88, 0.56, 0.7) if done_sub else Color(0.24, 0.34, 0.52, 0.5)),
				6
			))
			_sub_box.add_child(row_c)

			var r_hb := HBoxContainer.new()
			r_hb.add_theme_constant_override("separation", 8)
			row_c.add_child(r_hb)

			var l_left := UiTheme.label(sub_label, 13, GOLD if is_exact else Color(1, 1, 1), 3)
			l_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			l_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r_hb.add_child(l_left)

			var status_t: String = ("POSISI SAAT INI (%d RP)" % req_rp) if is_exact else (("TERCAPAI (%d+ RP)" % req_rp) if done_sub else ("Butuh %d RP (+%d)" % [req_rp, maxi(0, req_rp - rp)]))
			var l_right := UiTheme.label(status_t, 12, GOLD if is_exact else (Color(0.45, 0.92, 0.65) if done_sub else Color(0.32, 0.96, 0.68)), 2)
			r_hb.add_child(l_right)
