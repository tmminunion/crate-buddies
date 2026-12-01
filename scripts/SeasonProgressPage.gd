extends VBoxContainer
# SeasonProgressPage.gd — Halaman Rank & Road to Legendary AAA Cyberpunk Esports:
# - Header: tombol KEMBALI berbingkai emas, banner ROAD TO LEGENDARY bermahkota dua warna, pil S1-2026 / VP / SYNC
# - Kolom Kiri: Kartu Hero PANGKAT AKTIF chamfered cyber-glass + emblem besar + progress bar emas + 4 tile stat berikon
# - Kolom Kanan Atas: JALUR TEMBUSAN RANK >>> (7 kartu chamfered seragam ber-glow cyan/emas)
# - Kolom Kanan Bawah: DESKRIPSI RANK /// (3 kartu STAGE I/II/III ber-radar, sinar diagonal, armor sudut emas & pita status hex)

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const CyberPageKit = preload("res://scripts/CyberPageKit.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.80, 0.20)
const AMBER: Color = Color(1.0, 0.68, 0.14)
const PURPLE: Color = Color(0.74, 0.34, 1.0)

signal back_requested

var _season_pill: Label = null
var _vp_pill: Label = null
var _hero_panel: HeroFramePanel = null
var _hero_emblem_tex: TextureRect = null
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
	{"key": "Rookie", "title": "ROOKIE", "stars": 1, "col": Color(0.92, 0.58, 0.24), "sub_mins": [0, 25, 60], "cap": 120},
	{"key": "Veteran", "title": "VETERAN", "stars": 2, "col": Color(0.68, 0.82, 0.96), "sub_mins": [120, 200, 300], "cap": 420},
	{"key": "Elite", "title": "ELITE", "stars": 3, "col": Color(1.0, 0.80, 0.22), "sub_mins": [420, 560, 700], "cap": 850},
	{"key": "Pro", "title": "PRO", "stars": 4, "col": Color(0.18, 0.90, 1.0), "sub_mins": [850, 1000, 1150], "cap": 1300},
	{"key": "Master", "title": "MASTER", "stars": 5, "col": Color(0.74, 0.40, 1.0), "sub_mins": [1300, 1450, 1600], "cap": 1750},
	{"key": "Grand Master", "title": "G. MASTER", "stars": 6, "col": Color(1.0, 0.44, 0.20), "sub_mins": [1750, 1900, 2050], "cap": 2200},
	{"key": "Legendary", "title": "LEGENDARY", "stars": 7, "col": Color(0.94, 0.36, 1.0), "sub_mins": [2200], "cap": 2200},
]


class Gfx:
	static func chamfer_poly(w: float, h: float, pad: float, cut: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(pad + cut, pad),
			Vector2(w - pad - cut, pad),
			Vector2(w - pad, pad + cut),
			Vector2(w - pad, h - pad - cut),
			Vector2(w - pad - cut, h - pad),
			Vector2(pad + cut, h - pad),
			Vector2(pad, h - pad - cut),
			Vector2(pad, pad + cut),
		])

	static func draw_star5(canvas: CanvasItem, center: Vector2, r_out: float, r_in: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for k in range(10):
			var ang: float = -PI * 0.5 + float(k) * (PI / 5.0)
			var rad: float = r_out if (k % 2 == 0) else r_in
			pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
		canvas.draw_colored_polygon(pts, col)

	static func draw_crown(canvas: CanvasItem, cx: float, cy: float, half_w: float, height: float, col: Color) -> void:
		var top_y: float = cy - height * 0.55
		var mid_y: float = cy - height * 0.02
		var bot_y: float = cy + height * 0.48
		var pts := PackedVector2Array([
			Vector2(cx - half_w * 0.80, bot_y),
			Vector2(cx - half_w, top_y + height * 0.22),
			Vector2(cx - half_w * 0.42, mid_y),
			Vector2(cx, top_y),
			Vector2(cx + half_w * 0.42, mid_y),
			Vector2(cx + half_w, top_y + height * 0.22),
			Vector2(cx + half_w * 0.80, bot_y),
		])
		canvas.draw_colored_polygon(pts, col)
		canvas.draw_line(
			Vector2(cx - half_w * 0.80, bot_y + 1.5),
			Vector2(cx + half_w * 0.80, bot_y + 1.5),
			col.lightened(0.32),
			1.8,
			true
		)


# Ikon vektor tajam untuk header seksi dan 4 tile statistik hero
class StatIcon extends Control:
	var kind: String = "trophy"
	var accent: Color = Color(1.0, 0.80, 0.20)
	var with_medallion: bool = true

	func _init(icon_kind: String, col: Color, sz: float = 34.0, medallion: bool = true) -> void:
		kind = icon_kind
		accent = col
		with_medallion = medallion
		custom_minimum_size = Vector2(sz, sz)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var c: Vector2 = Vector2(w * 0.5, h * 0.5)
		var r: float = minf(w, h) * 0.46
		if with_medallion:
			draw_circle(c, r, Color(0.03, 0.08, 0.18, 0.92))
			draw_circle(c, r * 0.84, Color(accent.r, accent.g, accent.b, 0.14))
			draw_arc(c, r, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.72), 1.5, true)

		if kind == "crown":
			var cw: float = r * (0.95 if not with_medallion else 0.72)
			var ch: float = r * (1.05 if not with_medallion else 0.78)
			Gfx.draw_crown(self, c.x, c.y, cw, ch, accent)
		elif kind == "hexstar":
			var hex := PackedVector2Array()
			for k in range(6):
				var a: float = -PI * 0.5 + float(k) * (TAU / 6.0)
				hex.append(c + Vector2(cos(a), sin(a)) * (r * 0.92))
			var loop := hex.duplicate()
			loop.append(hex[0])
			draw_colored_polygon(hex, Color(accent.r, accent.g, accent.b, 0.18))
			draw_polyline(loop, accent, 1.6, true)
			Gfx.draw_star5(self, c, r * 0.46, r * 0.20, accent.lightened(0.35))
		elif kind == "trophy":
			var cup := PackedVector2Array([
				Vector2(c.x - r * 0.42, c.y - r * 0.44),
				Vector2(c.x + r * 0.42, c.y - r * 0.44),
				Vector2(c.x + r * 0.28, c.y + r * 0.08),
				Vector2(c.x - r * 0.28, c.y + r * 0.08),
			])
			draw_colored_polygon(cup, accent)
			draw_arc(Vector2(c.x - r * 0.40, c.y - r * 0.22), r * 0.18, PI * 0.5, PI * 1.5, 10, accent, 1.8, true)
			draw_arc(Vector2(c.x + r * 0.40, c.y - r * 0.22), r * 0.18, -PI * 0.5, PI * 0.5, 10, accent, 1.8, true)
			draw_line(Vector2(c.x, c.y + r * 0.06), Vector2(c.x, c.y + r * 0.36), accent, 2.4, true)
			draw_line(Vector2(c.x - r * 0.30, c.y + r * 0.40), Vector2(c.x + r * 0.30, c.y + r * 0.40), accent.lightened(0.28), 2.6, true)
		elif kind == "swords":
			var s: float = r * 0.48
			draw_line(Vector2(c.x - s, c.y + s), Vector2(c.x + s, c.y - s), accent.lightened(0.25), 2.4, true)
			draw_line(Vector2(c.x + s, c.y + s), Vector2(c.x - s, c.y - s), accent.lightened(0.25), 2.4, true)
			draw_line(Vector2(c.x - s * 0.85, c.y + s * 0.25), Vector2(c.x - s * 0.25, c.y + s * 0.85), accent, 2.2, true)
			draw_line(Vector2(c.x + s * 0.85, c.y + s * 0.25), Vector2(c.x + s * 0.25, c.y + s * 0.85), accent, 2.2, true)
		elif kind == "winrate":
			draw_arc(c, r * 0.52, 0.0, TAU, 20, accent, 1.8, true)
			Gfx.draw_star5(self, c, r * 0.36, r * 0.16, accent.lightened(0.30))
		elif kind == "flame":
			var fl := PackedVector2Array([
				Vector2(c.x, c.y - r * 0.58),
				Vector2(c.x + r * 0.38, c.y + r * 0.02),
				Vector2(c.x + r * 0.26, c.y + r * 0.46),
				Vector2(c.x, c.y + r * 0.56),
				Vector2(c.x - r * 0.26, c.y + r * 0.46),
				Vector2(c.x - r * 0.38, c.y + r * 0.02),
			])
			draw_colored_polygon(fl, accent)
			var inner_fl := PackedVector2Array([
				Vector2(c.x, c.y - r * 0.16),
				Vector2(c.x + r * 0.18, c.y + r * 0.22),
				Vector2(c.x, c.y + r * 0.42),
				Vector2(c.x - r * 0.18, c.y + r * 0.22),
			])
			draw_colored_polygon(inner_fl, Color(1.0, 0.96, 0.72))


# Banner judul tengah ROAD TO LEGENDARY bermahkota + rel cyan + sayap diagonal emas
class RankHeaderBanner extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(360, 62)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 0)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vb)

		var top_sp := Control.new()
		top_sp.custom_minimum_size = Vector2(0, 10)
		top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_sp)

		var title_hb := HBoxContainer.new()
		title_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		title_hb.add_theme_constant_override("separation", 8)
		title_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(title_hb)

		var l_road := UiTheme.label("ROAD TO", 26, Color(0.96, 0.99, 1.0), 6)
		LobbyKit.slant(l_road)
		l_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_hb.add_child(l_road)

		var l_leg := UiTheme.label("LEGENDARY", 26, GOLD, 6)
		LobbyKit.slant(l_leg)
		l_leg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_hb.add_child(l_leg)

		var sub_l := UiTheme.label("— SEASON RANK  ·  BATTLE FOR GLORY —", 10, Color(0.76, 0.90, 1.0), 2)
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub_l)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 120.0 or h < 36.0:
			return
		var cx: float = w * 0.5
		var half_top: float = minf(w * 0.47, 290.0)
		var half_bot: float = half_top - 32.0
		var wing := PackedVector2Array([
			Vector2(cx - half_top, 5.0),
			Vector2(cx + half_top, 5.0),
			Vector2(cx + half_bot, h - 4.0),
			Vector2(cx - half_bot, h - 4.0),
		])
		draw_colored_polygon(wing, Color(0.02, 0.06, 0.16, 0.80))

		# Rel energi cyan bawah & sisi miring
		var rail := PackedVector2Array([
			Vector2(cx - half_top, 5.0),
			Vector2(cx - half_bot, h - 4.0),
			Vector2(cx + half_bot, h - 4.0),
			Vector2(cx + half_top, 5.0),
		])
		draw_polyline(rail, Color(NEON.r, NEON.g, NEON.b, 0.24), 6.0, true)
		draw_polyline(rail, Color(NEON.r, NEON.g, NEON.b, 0.88), 1.8, true)

		# Sayap diagonal aksen emas di kanan & kiri
		draw_line(
			Vector2(cx - half_bot - 22.0, h - 18.0),
			Vector2(cx - half_bot - 6.0, h - 5.0),
			Color(GOLD.r, GOLD.g, GOLD.b, 0.86),
			3.2,
			true
		)
		draw_line(
			Vector2(cx + half_bot + 22.0, h - 18.0),
			Vector2(cx + half_bot + 6.0, h - 5.0),
			Color(GOLD.r, GOLD.g, GOLD.b, 0.86),
			3.2,
			true
		)

		# Mahkota emas mungil tepat di tengah atas
		Gfx.draw_crown(self, cx, 9.5, 14.0, 12.0, GOLD)


# Panel Kiri: PANGKAT AKTIF berbingkai chamfered cyber-glass + armor sudut emas
class HeroFramePanel extends PanelContainer:
	var accent: Color = GOLD

	func _init() -> void:
		custom_minimum_size = Vector2(296, 0)
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 12
		sb.content_margin_bottom = 14
		add_theme_stylebox_override("panel", sb)

	func set_accent(col: Color) -> void:
		accent = col
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 60.0:
			return
		var pad: float = 3.0
		var cut: float = 14.0
		var poly: PackedVector2Array = Gfx.chamfer_poly(w, h, pad, cut)
		draw_colored_polygon(poly, Color(0.025, 0.06, 0.145, 0.88))

		# Aura radial hangat di belakang emblem hero
		var aura_c := Vector2(w * 0.5, h * 0.29)
		draw_circle(aura_c, minf(w, h) * 0.36, Color(accent.r, accent.g, accent.b, 0.08))
		draw_circle(aura_c, minf(w, h) * 0.24, Color(GOLD.r, GOLD.g, GOLD.b, 0.11))

		# Bingkai cyan/aksen tipis di sekeliling
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.22), 5.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.72), 1.6, true)

		# Armor sudut emas tebal di kanan-atas dan kiri-bawah (khas mockup)
		var tr_armor := PackedVector2Array([
			Vector2(w * 0.58, pad),
			Vector2(w - pad - cut, pad),
			Vector2(w - pad, pad + cut),
			Vector2(w - pad, pad + cut + 32.0),
		])
		draw_polyline(tr_armor, Color(GOLD.r, GOLD.g, GOLD.b, 0.34), 7.0, true)
		draw_polyline(tr_armor, GOLD, 3.2, true)

		var bl_armor := PackedVector2Array([
			Vector2(pad, h - pad - cut - 36.0),
			Vector2(pad, h - pad - cut),
			Vector2(pad + cut, h - pad),
			Vector2(w * 0.46, h - pad),
		])
		draw_polyline(bl_armor, Color(GOLD.r, GOLD.g, GOLD.b, 0.34), 7.0, true)
		draw_polyline(bl_armor, GOLD, 3.2, true)


# Kartu 7 Rank seragam di JALUR TEMBUSAN RANK >>>
class RankLadderTile extends Control:
	signal clicked(idx: int)
	var tier_idx: int = 0
	var title_txt: String = "ROOKIE"
	var tier_col: Color = GOLD
	var is_cur: bool = false
	var is_sel: bool = false
	var unlocked: bool = false
	var _hover: bool = false

	func _init(idx: int, ttl: String, col: Color, cur: bool, sel: bool, unl: bool) -> void:
		tier_idx = idx
		title_txt = ttl
		tier_col = col
		is_cur = cur
		is_sel = sel
		unlocked = unl
		custom_minimum_size = Vector2(0, 126)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 3)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vb)

		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(68, 68)
		tex.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = CyberPageKit.rank_texture(idx)
		tex.modulate = Color(1.0, 1.0, 1.0, 1.0) if (unlocked or is_sel or is_cur) else Color(0.76, 0.82, 0.92, 0.92)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(tex)

		var lbl := UiTheme.label(ttl, 11, GOLD.lightened(0.18) if is_cur else Color(0.95, 0.98, 1.0), 3)
		LobbyKit.slant(lbl)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(lbl)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			if mb.pressed:
				clicked.emit(tier_idx)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 36.0:
			return
		var pad: float = 4.0 if (is_sel or is_cur) else 6.0
		var cut: float = 11.0
		var poly: PackedVector2Array = Gfx.chamfer_poly(w, h, pad, cut)

		var bg_col := Color(0.03, 0.07, 0.17, 0.86)
		if is_sel:
			bg_col = Color(0.05, 0.14, 0.28, 0.92)
		elif is_cur:
			bg_col = Color(0.14, 0.10, 0.04, 0.90)
		elif _hover:
			bg_col = Color(0.05, 0.11, 0.24, 0.90)
		draw_colored_polygon(poly, bg_col)

		# Pendaran lembut di belakang emblem
		var glow_c := Vector2(w * 0.5, h * 0.42)
		var aura_col: Color = NEON if is_sel else (GOLD if is_cur else tier_col)
		draw_circle(glow_c, minf(w, h) * 0.34, Color(aura_col.r, aura_col.g, aura_col.b, 0.16 if (is_sel or is_cur) else 0.09))

		var loop := poly.duplicate()
		loop.append(poly[0])
		if is_sel:
			draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.38), 7.5, true)
			draw_polyline(loop, NEON.lightened(0.28), 2.4, true)
			# Penanda bintang kecil bercahaya di bawah kartu terpilih
			Gfx.draw_star5(self, Vector2(w * 0.5, h - pad - 1.0), 5.5, 2.4, Color(0.95, 0.99, 1.0))
		elif is_cur:
			draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.42), 7.5, true)
			draw_polyline(loop, GOLD.lightened(0.20), 2.4, true)
		else:
			var b_a: float = 0.72 if (unlocked or _hover) else 0.46
			draw_polyline(loop, Color(tier_col.r, tier_col.g, tier_col.b, b_a * 0.35), 4.0, true)
			draw_polyline(loop, Color(tier_col.r, tier_col.g, tier_col.b, b_a), 1.6, true)


# Pita status heksagonal di bagian bawah setiap Stage Card (★ Kurang : ~20 RP / POSISI SAAT INI / TERCAPAI)
class HexStatusRibbon extends Control:
	var accent: Color = NEON
	var text_str: String = ""

	func _init(txt: String, col: Color) -> void:
		text_str = txt
		accent = col
		custom_minimum_size = Vector2(182, 34)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		var sp_l := Control.new()
		sp_l.custom_minimum_size = Vector2(20, 1)
		sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(sp_l)

		var lbl := UiTheme.label(txt, 12, Color(0.95, 0.99, 1.0), 3)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lbl)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 18.0:
			return
		var pad: float = 2.0
		var cut: float = 11.0
		var poly := PackedVector2Array([
			Vector2(pad + cut, pad),
			Vector2(w - pad - cut, pad),
			Vector2(w - pad, h * 0.5),
			Vector2(w - pad - cut, h - pad),
			Vector2(pad + cut, h - pad),
			Vector2(pad, h * 0.5),
		])
		draw_colored_polygon(poly, Color(0.03, 0.08, 0.19, 0.92))
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.30), 4.8, true)
		draw_polyline(loop, accent, 1.6, true)

		# Medali bintang bercahaya di sisi kiri pita
		var sc := Vector2(22.0, h * 0.5)
		draw_circle(sc, 9.5, Color(accent.r, accent.g, accent.b, 0.26))
		draw_arc(sc, 9.5, 0.0, TAU, 18, accent.lightened(0.25), 1.4, true)
		Gfx.draw_star5(self, sc, 6.2, 2.7, accent.lightened(0.45))


# Kartu Divisi STAGE I / II / III dengan cincin radar, sinar emas diagonal & armor sudut
class RankStageCard extends PanelContainer:
	var accent: Color = GOLD
	var highlight: bool = false

	func _init(col: Color, is_hl: bool = false) -> void:
		accent = col
		highlight = is_hl
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 12
		sb.content_margin_bottom = 14
		add_theme_stylebox_override("panel", sb)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 60.0:
			return
		var pad: float = 3.0
		var cut: float = 13.0
		var poly: PackedVector2Array = Gfx.chamfer_poly(w, h, pad, cut)
		draw_colored_polygon(poly, Color(0.025, 0.06, 0.145, 0.88))

		# Cincin radar konsentris halus di belakang emblem
		var rc := Vector2(w * 0.5, h * 0.38)
		var base_r: float = minf(w, h) * 0.34
		draw_arc(rc, base_r, 0.0, TAU, 36, Color(NEON.r, NEON.g, NEON.b, 0.09), 1.4, true)
		draw_arc(rc, base_r * 1.32, 0.0, TAU, 40, Color(NEON.r, NEON.g, NEON.b, 0.06), 1.2, true)
		draw_circle(rc, base_r * 0.85, Color(accent.r, accent.g, accent.b, 0.11 if highlight else 0.07))

		# Sinar diagonal emas halus di sisi bawah
		var ray_col := Color(GOLD.r, GOLD.g, GOLD.b, 0.10 if highlight else 0.06)
		draw_colored_polygon(PackedVector2Array([
			Vector2(pad + 6.0, h * 0.62),
			Vector2(w * 0.42, h - pad - 4.0),
			Vector2(pad + cut, h - pad - 4.0),
			Vector2(pad + 6.0, h * 0.78),
		]), ray_col)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w - pad - 6.0, h * 0.62),
			Vector2(w - pad - 6.0, h * 0.78),
			Vector2(w - pad - cut, h - pad - 4.0),
			Vector2(w * 0.58, h - pad - 4.0),
		]), ray_col)

		# Bingkai luar cyber
		var loop := poly.duplicate()
		loop.append(poly[0])
		var rim_c: Color = GOLD if highlight else Color(NEON.r, NEON.g, NEON.b, 0.72)
		draw_polyline(loop, Color(rim_c.r, rim_c.g, rim_c.b, 0.24), 5.0, true)
		draw_polyline(loop, rim_c, 1.8 if highlight else 1.5, true)

		# Siku cyan di kiri-atas
		var tl_b := PackedVector2Array([
			Vector2(pad, pad + cut + 24.0),
			Vector2(pad, pad + cut),
			Vector2(pad + cut, pad),
			Vector2(pad + cut + 30.0, pad),
		])
		draw_polyline(tl_b, Color(NEON.r, NEON.g, NEON.b, 0.35), 5.5, true)
		draw_polyline(tl_b, NEON.lightened(0.22), 2.4, true)

		# Armor sudut emas tebal di kiri-bawah & kanan-bawah
		var bl_a := PackedVector2Array([
			Vector2(pad, h - pad - cut - 18.0),
			Vector2(pad, h - pad - cut),
			Vector2(pad + cut, h - pad),
			Vector2(pad + cut + 32.0, h - pad),
		])
		draw_polyline(bl_a, Color(GOLD.r, GOLD.g, GOLD.b, 0.36), 6.5, true)
		draw_polyline(bl_a, GOLD, 3.0, true)

		var br_a := PackedVector2Array([
			Vector2(w - pad - cut - 32.0, h - pad),
			Vector2(w - pad - cut, h - pad),
			Vector2(w - pad, h - pad - cut),
			Vector2(w - pad, h - pad - cut - 18.0),
		])
		draw_polyline(br_a, Color(GOLD.r, GOLD.g, GOLD.b, 0.36), 6.5, true)
		draw_polyline(br_a, GOLD, 3.0, true)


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

func _make_section_hdr(title_txt: String, accent_mark: String) -> Dictionary:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	h.add_theme_constant_override("separation", 7)

	h.add_child(StatIcon.new("hexstar", GOLD, 18.0, false))

	var lbl := UiTheme.label(title_txt, 13, Color(0.96, 0.98, 1.0), 3)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	LobbyKit.slant(lbl)
	h.add_child(lbl)

	var mark := UiTheme.label(accent_mark, 13, GOLD, 3)
	LobbyKit.slant(mark)
	h.add_child(mark)

	return {"row": h, "label": lbl}

func _make_stat_tile(title_txt: String, icon_kind: String, accent: Color) -> Dictionary:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := LobbyKit.neon_box(Color(0.03, 0.08, 0.19, 0.86), 10, Color(NEON.r, NEON.g, NEON.b, 0.42), 1, 0.15, 7)
	tile.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	hb.add_theme_constant_override("separation", 8)
	tile.add_child(hb)

	hb.add_child(StatIcon.new(icon_kind, accent, 34.0, true))

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	hb.add_child(vb)

	var k_l := UiTheme.label(title_txt, 10, Color(0.74, 0.86, 1.0), 2)
	k_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(k_l)

	var v_l := UiTheme.label("0", 16, Color(1.0, 1.0, 1.0), 3)
	v_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	LobbyKit.slant(v_l)
	vb.add_child(v_l)

	return {"panel": tile, "val": v_l}

func _build_ui() -> void:
	# 1. TOP BAR: KEMBALI emas | ROAD TO LEGENDARY bermahkota | S1-2026 + VP + SYNC
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(head)

	var back_b := LobbyKit.cyber_back("KEMBALI", GOLD, Vector2(146, 46))
	back_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_b.pressed.connect(func(): back_requested.emit())
	head.add_child(back_b)

	var banner := RankHeaderBanner.new()
	head.add_child(banner)

	var right_hb := HBoxContainer.new()
	right_hb.add_theme_constant_override("separation", 7)
	right_hb.alignment = BoxContainer.ALIGNMENT_END
	head.add_child(right_hb)

	_season_pill = LobbyKit.pill("S1-2026", Color(0.10, 0.42, 0.78), Color(0.90, 0.98, 1.0))
	_season_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_hb.add_child(_season_pill)

	_vp_pill = LobbyKit.pill("0 VP", Color(0.68, 0.44, 0.08), GOLD)
	_vp_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_hb.add_child(_vp_pill)

	var sync_b := LobbyKit.plate("SYNC", PURPLE, 13, Vector2(88, 42))
	sync_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_leaderboard"):
				rc.fetch_leaderboard(25)
	)
	right_hb.add_child(sync_b)

	_countdown_timer = Timer.new()
	_countdown_timer.wait_time = 30.0
	_countdown_timer.autostart = true
	_countdown_timer.timeout.connect(_update_season_pill)
	add_child(_countdown_timer)

	# 2. MAIN 2-COLUMN BODY
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	# --- Kolom Kiri: Kartu Hero PANGKAT AKTIF ---
	_hero_panel = HeroFramePanel.new()
	body.add_child(_hero_panel)

	var hero_vb := VBoxContainer.new()
	hero_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_vb.add_theme_constant_override("separation", 5)
	_hero_panel.add_child(hero_vb)

	var hero_hdr := HBoxContainer.new()
	hero_hdr.alignment = BoxContainer.ALIGNMENT_BEGIN
	hero_hdr.add_theme_constant_override("separation", 6)
	hero_vb.add_child(hero_hdr)
	hero_hdr.add_child(StatIcon.new("crown", GOLD, 18.0, false))
	var h_ttl := UiTheme.label("PANGKAT AKTIF", 12, Color(0.95, 0.97, 1.0), 3)
	h_ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hero_hdr.add_child(h_ttl)

	var emb_center := CenterContainer.new()
	emb_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_vb.add_child(emb_center)
	_hero_emblem_tex = TextureRect.new()
	_hero_emblem_tex.custom_minimum_size = Vector2(146, 146)
	_hero_emblem_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_emblem_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hero_emblem_tex.texture = CyberPageKit.rank_texture(0)
	emb_center.add_child(_hero_emblem_tex)

	_hero_stars_lbl = UiTheme.label("★ (1 BINTANG)", 12, GOLD, 3)
	hero_vb.add_child(_hero_stars_lbl)

	_hero_tier_lbl = UiTheme.label("ROOKIE C", 25, Color(1.0, 1.0, 1.0), 6)
	LobbyKit.slant(_hero_tier_lbl)
	hero_vb.add_child(_hero_tier_lbl)

	_hero_rp_lbl = UiTheme.label("100 RP  |  Lv. 1", 12, Color(0.84, 0.92, 1.0), 2)
	hero_vb.add_child(_hero_rp_lbl)

	_hero_bar = CyberPageKit.cyber_bar(13.0, AMBER)
	hero_vb.add_child(_hero_bar)

	_next_lbl = UiTheme.label("Pencapaian Berikutnya → memuat...", 11, Color(0.76, 0.88, 1.0), 2)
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

	var t_wins: Dictionary = _make_stat_tile("Kemenangan", "trophy", GOLD)
	var t_matches: Dictionary = _make_stat_tile("Match", "swords", NEON)
	var t_wr: Dictionary = _make_stat_tile("Winrate", "winrate", GOLD)
	var t_streak: Dictionary = _make_stat_tile("Win Streak", "flame", Color(1.0, 0.56, 0.18))
	_stat_wins = t_wins["val"] as Label
	_stat_matches = t_matches["val"] as Label
	_stat_wr = t_wr["val"] as Label
	_stat_streak = t_streak["val"] as Label
	stat_grid.add_child(t_wins["panel"] as Control)
	stat_grid.add_child(t_matches["panel"] as Control)
	stat_grid.add_child(t_wr["panel"] as Control)
	stat_grid.add_child(t_streak["panel"] as Control)

	# --- Kolom Kanan: JALUR TEMBUSAN RANK + DESKRIPSI RANK ---
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 10)
	body.add_child(right_vb)

	# Kanan Atas: JALUR TEMBUSAN RANK >>>
	var track_box := PanelContainer.new()
	track_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.02, 0.05, 0.13, 0.72), 14, Color(NEON.r, NEON.g, NEON.b, 0.45), 1, 0.22, 10))
	right_vb.add_child(track_box)

	var track_vb := VBoxContainer.new()
	track_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_vb.add_theme_constant_override("separation", 8)
	track_box.add_child(track_vb)

	var th: Dictionary = _make_section_hdr("JALUR TEMBUSAN RANK", ">>>")
	track_vb.add_child(th["row"] as Control)

	_ladder_row = HBoxContainer.new()
	_ladder_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ladder_row.add_theme_constant_override("separation", 6)
	track_vb.add_child(_ladder_row)

	# Kanan Bawah: DESKRIPSI RANK ///
	var sub_box := PanelContainer.new()
	sub_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.02, 0.05, 0.13, 0.72), 14, Color(NEON.r, NEON.g, NEON.b, 0.45), 1, 0.22, 10))
	right_vb.add_child(sub_box)

	var sub_vb := VBoxContainer.new()
	sub_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_vb.add_theme_constant_override("separation", 8)
	sub_box.add_child(sub_vb)

	var sh: Dictionary = _make_section_hdr("DESKRIPSI RANK", "///")
	_sub_hdr_lbl = sh["label"] as Label
	sub_vb.add_child(sh["row"] as Control)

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
	_season_pill.text = season_s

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
	var vp: int = 0
	var wins: int = 0
	var matches: int = 0
	var b_streak: int = 0
	var tier_s: String = "Rookie C"
	var lv_n: int = 1
	if rc != null:
		if "rank_points" in rc:
			rp = int(rc.rank_points)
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
		_hero_panel.set_accent(cur_col)
	if _hero_emblem_tex != null:
		_hero_emblem_tex.texture = CyberPageKit.rank_texture(cur_major_idx)
	if _hero_stars_lbl != null:
		_hero_stars_lbl.text = "%s (%d BINTANG)" % [CyberPageKit.stars_text(cur_major_idx), cur_major_idx + 1]
	if _hero_tier_lbl != null:
		_hero_tier_lbl.text = tier_s.to_upper()
	if _hero_rp_lbl != null:
		_hero_rp_lbl.text = "%d RP  |  Lv. %d" % [rp, lv_n]

	var ratio_val: float = 1.0
	var next_txt: String = "Puncak Legendary 7★ Tercapai!"
	if rc != null and rc.has_method("next_tier_info"):
		var nti: Dictionary = rc.next_tier_info(rp)
		ratio_val = float(nti.get("ratio", 0.0))
		if not bool(nti.get("is_max", false)):
			var rem: int = int(nti.get("remaining_rp", 0))
			next_txt = "Pencapaian Berikutnya → +%d RP" % rem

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

	# 1. JALUR TEMBUSAN RANK (7 kartu chamfered seragam)
	if _ladder_row != null:
		for ch in _ladder_row.get_children():
			ch.queue_free()
		for i in range(MAJOR_TIERS.size()):
			var td: Dictionary = MAJOR_TIERS[i]
			var subs: Array = td["sub_mins"]
			var base_rp: int = int(subs[0])
			var tile := RankLadderTile.new(
				i,
				String(td["title"]),
				td["col"] as Color,
				i == cur_major_idx,
				i == sel_idx,
				rp >= base_rp
			)
			tile.clicked.connect(_select_major)
			_ladder_row.add_child(tile)

	# 2. DESKRIPSI RANK (3 Kartu STAGE I / II / III atau 1 Kartu Agung Legendary)
	var sel_td: Dictionary = MAJOR_TIERS[sel_idx]
	var sel_subs: Array = sel_td["sub_mins"]
	var sel_col: Color = sel_td["col"]

	if _sub_hdr_lbl != null:
		_sub_hdr_lbl.text = "DESKRIPSI RANK  ·  %s" % String(sel_td["key"]).to_upper()

	if _sub_row != null:
		for ch in _sub_row.get_children():
			ch.queue_free()
		var labels: Array = ["C", "B", "A"] if sel_subs.size() == 3 else ["PEAK"]
		var stages: Array = ["STAGE I", "STAGE II", "STAGE III"] if sel_subs.size() == 3 else ["PEAK STAGE · 7★"]
		var stage_stars: Array = ["★", "★★", "★★★"] if sel_subs.size() == 3 else ["★★★★★★★"]

		for s_i in range(sel_subs.size()):
			var req_rp: int = int(sel_subs[s_i])
			var sub_label: String = ("%s %s" % [String(sel_td["key"]), String(labels[s_i])]) if sel_subs.size() == 3 else "LEGENDARY"
			var is_exact: bool = (sub_label.to_lower() == tier_s.to_lower())
			var done_sub: bool = rp >= req_rp

			var card := RankStageCard.new(sel_col, is_exact)
			_sub_row.add_child(card)

			var cvb := VBoxContainer.new()
			cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
			cvb.alignment = BoxContainer.ALIGNMENT_CENTER
			cvb.add_theme_constant_override("separation", 5)
			card.add_child(cvb)

			# Top STAGE I / II / III pill
			var st_pill_wrap := CenterContainer.new()
			cvb.add_child(st_pill_wrap)
			var st_pill := LobbyKit.pill(String(stages[s_i]), Color(0.05, 0.11, 0.24), Color(0.84, 0.93, 1.0))
			st_pill_wrap.add_child(st_pill)

			# Emblem Rank besar di tengah
			var emb_c := CenterContainer.new()
			cvb.add_child(emb_c)
			var d_tex := TextureRect.new()
			var esz: float = 98.0 if sel_subs.size() == 1 else 86.0
			d_tex.custom_minimum_size = Vector2(esz, esz)
			d_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			d_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			d_tex.texture = CyberPageKit.rank_texture(sel_idx)
			d_tex.modulate = Color(1.0, 1.0, 1.0, 1.0) if (done_sub or is_exact) else Color(0.86, 0.90, 0.96, 0.95)
			emb_c.add_child(d_tex)

			# Baris bintang emas
			cvb.add_child(UiTheme.label(String(stage_stars[s_i]), 14, GOLD, 3))

			# Nama divisi putih tebal
			var d_name := UiTheme.label(sub_label.to_upper(), 20 if sel_subs.size() == 1 else 18, Color(1.0, 1.0, 1.0), 5)
			LobbyKit.slant(d_name)
			cvb.add_child(d_name)

			# Syarat RP
			cvb.add_child(UiTheme.label("Syarat : %d RP" % req_rp, 12, Color(0.76, 0.88, 1.0), 2))

			# Spacer fleksibel supaya pita hex rapi di bawah
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(0, 4)
			cvb.add_child(sp)

			# Pita status heksagonal bawah
			var rib_txt: String = "POSISI SAAT INI" if is_exact else ("TERCAPAI" if done_sub else "Kurang : ~%d RP" % maxi(0, req_rp - rp))
			var rib_col: Color = GOLD if is_exact else (Color(0.24, 0.94, 0.66) if done_sub else NEON)
			cvb.add_child(HexStatusRibbon.new(rib_txt, rib_col))
