extends VBoxContainer
# SeasonProgressPage.gd — Halaman mandiri Progres Tier & Season (terpisah dari RankingPanel agar modular).

const UiTheme = preload("res://scripts/UiTheme.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)

signal back_requested

var _season_lbl: Label = null
var _tier_lbl: Label = null
var _next_lbl: Label = null
var _bar: ProgressBar = null
var _steps_box: VBoxContainer = null

const LADDER: Array = [
	[0, "Rookie C", "🌱"],
	[25, "Rookie B", "🌱"],
	[60, "Rookie A", "🌱"],
	[120, "Veteran C", "🛡️"],
	[200, "Veteran B", "🛡️"],
	[300, "Veteran A", "🛡️"],
	[420, "Elite C", "🔥"],
	[560, "Elite B", "🔥"],
	[700, "Elite A", "🔥"],
	[850, "Pro C", "💎"],
	[1000, "Pro B", "💎"],
	[1150, "Pro A", "💎"],
	[1300, "Master C", "⚔️"],
	[1450, "Master B", "⚔️"],
	[1600, "Master A", "⚔️"],
	[1750, "Grand Master C", "🔱"],
	[1900, "Grand Master B", "🔱"],
	[2050, "Grand Master A", "🔱"],
	[2200, "Legendary", "👑"],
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

	var title_l := UiTheme.label("PROGRES SEASON & RANK", 26, GOLD, 7)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.08, 0.19, 0.94), Color(NEON.r, NEON.g, NEON.b, 0.72), 10))
	add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	_season_lbl = UiTheme.label("Season: S1-2026", 15, GOLD, 4)
	_season_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(_season_lbl)

	_tier_lbl = UiTheme.label("🌱 Rookie C · 100 RP · Lv.1", 14, Color(1, 1, 1), 3)
	_tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(_tier_lbl)

	_next_lbl = UiTheme.label("Target berikutnya: memuat...", 12, Color(0.32, 0.96, 0.68), 2)
	_next_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(_next_lbl)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.12, 0.25, 0.95)
	bg.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.18, 0.90, 0.62, 0.95)
	fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	vb.add_child(_bar)

	var list_card := PanelContainer.new()
	list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.95), Color(0.24, 0.46, 0.76, 0.65), 10))
	add_child(list_card)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_child(sc)

	_steps_box = VBoxContainer.new()
	_steps_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steps_box.add_theme_constant_override("separation", 6)
	sc.add_child(_steps_box)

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

	if _season_lbl != null:
		_season_lbl.text = "Season Aktif: %s" % season_s
	var badge_s: String = str(rc.tier_badge(tier_s)) if (rc != null and rc.has_method("tier_badge")) else "🌱"
	if _tier_lbl != null:
		_tier_lbl.text = "%s %s · %d RP · Lv.%d (%d XP)" % [badge_s, tier_s, rp, lv_n, xp]

	if rc != null and rc.has_method("next_tier_info"):
		var nti: Dictionary = rc.next_tier_info(rp)
		if _bar != null:
			_bar.value = float(nti.get("ratio", 0.0)) * 100.0
		if _next_lbl != null:
			if bool(nti.get("is_max", false)):
				_next_lbl.text = "👑 Puncak Rank Tercapai: LEGENDARY (%d RP)" % rp
			else:
				var nt: String = String(nti.get("next_tier", ""))
				var rem: int = int(nti.get("remaining_rp", 0))
				var nb: String = str(rc.tier_badge(nt)) + " " if rc.has_method("tier_badge") else ""
				_next_lbl.text = "Target berikutnya: %s%s (+%d RP lagi)" % [nb, nt, rem]

	if _steps_box != null:
		for ch in _steps_box.get_children():
			ch.queue_free()
		for row in LADDER:
			var min_rp: int = int(row[0])
			var t_name: String = String(row[1])
			var t_ico: String = String(row[2])
			var reached: bool = rp >= min_rp
			var is_cur: bool = (t_name == tier_s)
			var r_card := PanelContainer.new()
			r_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var bcol: Color = GOLD if is_cur else (Color(0.20, 0.88, 0.56, 0.72) if reached else Color(0.25, 0.36, 0.54, 0.45))
			r_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.08, 0.16, 0.32, 0.95) if is_cur else Color(0.04, 0.09, 0.20, 0.88), bcol, 6))
			_steps_box.add_child(r_card)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			r_card.add_child(hb)

			var l1 := UiTheme.label("%s %s" % [t_ico, t_name], 13, GOLD if is_cur else (Color(1, 1, 1) if reached else Color(0.65, 0.74, 0.88)), 3)
			l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(l1)

			var status_s: String = ("AKTIF · %d+ RP" % min_rp) if is_cur else (("TERCAPAI · %d+ RP" % min_rp) if reached else ("%d RP" % min_rp))
			var l2 := UiTheme.label(status_s, 12, GOLD if is_cur else (Color(0.45, 0.92, 0.65) if reached else Color(0.55, 0.65, 0.80)), 2)
			hb.add_child(l2)
