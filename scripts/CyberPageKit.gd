extends RefCounted
# CyberPageKit.gd — Kit UI Futuristik Cyberpunk 100% satu DNA dengan Main Menu & LobbyKit:
# - Preload 7 Emblem Rank kustom (1★ Rookie -> 7★ Legendary)
# - CyberGlassPanel: panel kaca semi-transparan ber-glow neon + siku HUD sudut (corner brackets)
# - RankEmblemWidget: emblem rank PNG + cincin radar/energi siber berputar halus
# - page_header: tombol pelat neon + pita heksagon ModeBanner + font miring sporty LobbyKit.slant
# - sec_title & cyber_bar: judul seksi bilah laser & progress bar neon berpendar

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")

const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)
const MAGENTA: Color = Color(0.92, 0.26, 0.88)

const RANK_EMBLEMS: Array = [
	preload("res://assets/ranks/rank_0.png"),
	preload("res://assets/ranks/rank_1.png"),
	preload("res://assets/ranks/rank_2.png"),
	preload("res://assets/ranks/rank_3.png"),
	preload("res://assets/ranks/rank_4.png"),
	preload("res://assets/ranks/rank_5.png"),
	preload("res://assets/ranks/rank_6.png"),
]

const MAJOR_THRESHOLDS: Array = [0, 120, 420, 850, 1300, 1750, 2200]
const MAJOR_COLORS: Array = [
	Color(0.86, 0.56, 0.30), # Rookie
	Color(0.68, 0.82, 0.96), # Veteran
	Color(1.0, 0.78, 0.22),  # Elite
	Color(0.18, 0.90, 0.98), # Pro
	Color(0.74, 0.42, 1.0),  # Master
	Color(1.0, 0.54, 0.16),  # Grand Master
	Color(1.0, 0.28, 0.42),  # Legendary
]

static func major_index_for_rp(rp: int) -> int:
	var idx: int = 0
	for i in range(MAJOR_THRESHOLDS.size()):
		if rp >= int(MAJOR_THRESHOLDS[i]):
			idx = i
	return idx

static func major_index_for_tier(tier_s: String) -> int:
	var s: String = tier_s.strip_edges().to_lower()
	if s.begins_with("legendary"):
		return 6
	if s.begins_with("grand master"):
		return 5
	if s.begins_with("master"):
		return 4
	if s.begins_with("pro"):
		return 3
	if s.begins_with("elite"):
		return 2
	if s.begins_with("veteran"):
		return 1
	return 0

static func rank_texture(major_idx: int) -> Texture2D:
	var ci: int = clampi(major_idx, 0, RANK_EMBLEMS.size() - 1)
	return RANK_EMBLEMS[ci] as Texture2D

static func stars_text(major_idx: int) -> String:
	var n: int = clampi(major_idx + 1, 1, 7)
	var out: String = ""
	for _i in range(n):
		out += "★"
	return out


# Panel kaca futuristik semi-transparan + outer glow + siku HUD sudut (corner brackets)
class CyberGlassPanel extends PanelContainer:
	var accent: Color = Color(0.18, 0.88, 1.0)
	var corner_len: float = 14.0

	func _init(ac: Color = Color(0.18, 0.88, 1.0), pad: int = 12, radius: int = 14, glow: float = 0.42, bg_alpha: float = 0.76) -> void:
		accent = ac
		var sb := LobbyKit.neon_box(Color(0.02, 0.06, 0.16, bg_alpha), radius, Color(ac.r, ac.g, ac.b, 0.78), 2, glow, pad)
		add_theme_stylebox_override("panel", sb)

	func set_accent(ac: Color, pad: int = 12, radius: int = 14, glow: float = 0.48, bg_alpha: float = 0.76, bw: int = 2) -> void:
		accent = ac
		var sb := LobbyKit.neon_box(Color(0.02, 0.06, 0.16, bg_alpha), radius, Color(ac.r, ac.g, ac.b, 0.88), bw, glow, pad)
		add_theme_stylebox_override("panel", sb)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 30.0:
			return
		var cl: float = minf(corner_len, minf(w, h) * 0.25)
		var b_col := Color(accent.r, accent.g, accent.b, 0.96).lightened(0.28)
		var m: float = 4.0
		# 4 siku HUD futuristik di sudut
		draw_polyline(PackedVector2Array([Vector2(m, m + cl), Vector2(m, m), Vector2(m + cl, m)]), b_col, 2.5, true)
		draw_polyline(PackedVector2Array([Vector2(w - m - cl, m), Vector2(w - m, m), Vector2(w - m, m + cl)]), b_col, 2.5, true)
		draw_polyline(PackedVector2Array([Vector2(m, h - m - cl), Vector2(m, h - m), Vector2(m + cl, h - m)]), b_col, 2.5, true)
		draw_polyline(PackedVector2Array([Vector2(w - m - cl, h - m), Vector2(w - m, h - m), Vector2(w - m, h - m - cl)]), b_col, 2.5, true)
		# Garis scan laser halus di tengah atas
		var lx: float = minf(68.0, w * 0.22)
		draw_line(Vector2(w * 0.5 - lx, 2.5), Vector2(w * 0.5 + lx, 2.5), Color(b_col.r, b_col.g, b_col.b, 0.55), 2.0)


# Widget Emblem Rank PNG + cincin radar energi siber berputar di belakangnya
class RankEmblemWidget extends Control:
	var major_idx: int = 0
	var _tex_rect: TextureRect = null
	var _t: float = 0.0
	var _anim: bool = true

	func _init(idx: int = 0, sz: float = 96.0, animated: bool = true) -> void:
		major_idx = clampi(idx, 0, 6)
		_anim = animated
		custom_minimum_size = Vector2(sz, sz)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		_tex_rect = TextureRect.new()
		_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex_rect.texture = RANK_EMBLEMS[major_idx] as Texture2D
		add_child(_tex_rect)
		set_process(animated)

	func set_rank(idx: int, locked: bool = false) -> void:
		major_idx = clampi(idx, 0, 6)
		if _tex_rect != null:
			_tex_rect.texture = RANK_EMBLEMS[major_idx] as Texture2D
			_tex_rect.modulate = Color(0.52, 0.58, 0.72, 0.80) if locked else Color(1, 1, 1, 1)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.46
		if r < 14.0:
			return
		var c: Vector2 = size * 0.5
		var col: Color = MAJOR_COLORS[clampi(major_idx, 0, MAJOR_COLORS.size() - 1)]
		# Pendaran radial tipis di belakang emblem
		draw_circle(c, r * 0.92, Color(col.r, col.g, col.b, 0.14))
		if not _anim:
			return
		# 3 segmen cincin radar HUD berputar
		var a0: float = _t * 0.85
		for k in range(3):
			var sa: float = a0 + float(k) * (TAU / 3.0)
			draw_arc(c, r, sa, sa + 1.15, 18, Color(col.r, col.g, col.b, 0.72), 2.2, true)
		if major_idx >= 5:
			# Halo kedua berlawanan arah (emas-cyan) untuk Grand Master & Legendary 7★
			var a1: float = -_t * 1.15
			var c2: Color = Color(0.18, 0.94, 1.0, 0.78) if major_idx == 6 else Color(1.0, 0.84, 0.22, 0.65)
			for k in range(4):
				var sb: float = a1 + float(k) * (TAU * 0.25)
				draw_arc(c, r * 0.84, sb, sb + 0.78, 14, c2, 1.8, true)


# Header halaman futuristik 100% seragam dengan Main Menu & 15 Sub-Lobi (tombol pelat + pita heksagon + slant)
static func page_header(title_txt: String, sub_txt: String, accent: Color, right_controls: Array, on_back: Callable) -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.alignment = BoxContainer.ALIGNMENT_CENTER

	var back_b := LobbyKit.cyber_back("KEMBALI", Color(0.18, 0.88, 1.0), Vector2(154, 48))
	back_b.pressed.connect(on_back)
	head.add_child(back_b)

	var banner := LobbyKit.ModeBanner.new(title_txt, sub_txt, accent)
	banner.custom_minimum_size = Vector2(280, 54)
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Terapkan huruf tebal miring (slant) khas lobi utama pada judul pita heksagon
	for ch in banner.get_children():
		if ch is VBoxContainer:
			for sub in ch.get_children():
				if sub is Label and (sub as Label).text == title_txt:
					LobbyKit.slant(sub as Label)
	head.add_child(banner)

	if not right_controls.is_empty():
		var right_hb := HBoxContainer.new()
		right_hb.add_theme_constant_override("separation", 8)
		right_hb.alignment = BoxContainer.ALIGNMENT_END
		head.add_child(right_hb)
		for rc_node in right_controls:
			if rc_node is Control:
				(rc_node as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
				right_hb.add_child(rc_node as Control)
	return head


# Judul seksi dengan bilah neon vertikal + huruf miring sporty (LobbyKit.slant)
static func sec_title(txt: String, accent: Color = NEON, right_node: Control = null) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)

	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(4, 18)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)

	var lbl := UiTheme.label(txt, 14, accent.lightened(0.40), 4)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	LobbyKit.slant(lbl)
	h.add_child(lbl)

	if right_node != null:
		h.add_child(right_node)
	return h


# Progress bar cyberpunk berpendar neon
static func cyber_bar(height: float = 12.0, fill_col: Color = NEON) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 0.0
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, height)
	var rad: int = int(height * 0.5)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.06, 0.15, 0.92)
	bg.border_color = Color(fill_col.r, fill_col.g, fill_col.b, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(rad)
	var fl := StyleBoxFlat.new()
	fl.bg_color = fill_col
	fl.set_corner_radius_all(rad)
	fl.shadow_color = Color(fill_col.r, fill_col.g, fill_col.b, 0.65)
	fl.shadow_size = 6
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fl)
	return pb
