extends VBoxContainer
# WorkshopPage.gd — Halaman Victory Shop & Bengkel Kustomisasi Buddy bergaya AAA Hexagon HUD Cyber-Esports:
# - Header: tombol KEMBALI cyan ber-chevron, banner trapezoid VICTORY SHOP bermahkota emas dua warna, pil saldo VP emas, & tombol SINKRON
# - Kolom Kiri: Showcase Buddy berbingkai cyber-glass ber-armor sudut emas + cincin radar heksagonal holografik + pil loadout aktif
# - Kolom Kanan: Panel Katalog berbingkai HUD cyan-ke-magenta + 4 tab kategori heksagonal + kartu item dengan lencana swatch heksagon & tombol aksi cyber

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")
const RacingCatalog = preload("res://modes/racing/RacingCatalog.gd")

const NEON: Color = Color(0.16, 0.88, 1.0)
const AQUA: Color = Color(0.14, 0.98, 0.92)
const GOLD: Color = Color(1.0, 0.80, 0.16)
const COPPER: Color = Color(0.94, 0.56, 0.18)
const EMERALD: Color = Color(0.16, 0.96, 0.60)
const MAGENTA: Color = Color(0.88, 0.24, 1.0)

const PAGE_SIZE: int = 6

const MODE_TABS: Array = [
	{"id": "all", "title": "SEMUA", "sub": "All Modes", "icon": "★", "col": GOLD},
	{"id": "br", "title": "BR", "sub": "Battle Royale", "icon": "🪂", "col": Color(1.0, 0.68, 0.16)},
	{"id": "tdm", "title": "TDM", "sub": "Team Deathmatch", "icon": "⚔️", "col": NEON},
	{"id": "racing", "title": "RACING", "sub": "Cup Racing", "icon": "🏁", "col": EMERALD},
	{"id": "cupball", "title": "BALL", "sub": "Cup Ball 5v5", "icon": "⚽", "col": Color(0.32, 0.72, 1.0)},
	{"id": "other", "title": "LAINNYA", "sub": "LTM & DLC", "icon": "❖", "col": MAGENTA},
]

const ITEM_CATS: Array = [
	{"id": "all", "label": "SEMUA"},
	{"id": "finish", "label": "SKIN"},
	{"id": "hat", "label": "KEPALA"},
	{"id": "trail", "label": "JEJAK"},
	{"id": "celeb", "label": "SELEBRASI"},
	{"id": "racing_gear", "label": "KART & ACC"},
	{"id": "dlc", "label": "MAP / DLC"},
	{"id": "bgm", "label": "MUSIK"},
]

const CAR_META: Dictionary = {
	"hover": {"title": "Hover Pulse", "subtitle": "Mobil melayang futuristik anti-gravitasi", "icon": "🛸", "color": Color(0.18, 0.88, 1.0), "accent": Color(0.55, 0.98, 1.0)},
	"muscle": {"title": "V8 Muscle GT", "subtitle": "Torsi buas dengan bodi klasik berotot", "icon": "🏎️", "color": Color(0.96, 0.34, 0.22), "accent": Color(1.0, 0.78, 0.24)},
	"retro": {"title": "Retro Turbo", "subtitle": "Desain balap klasik hadiah Misi Harian", "icon": "🚗", "color": Color(0.96, 0.76, 0.18), "accent": Color(1.0, 0.94, 0.62)},
	"truck": {"title": "Titan Truck", "subtitle": "Bodi berat tahan benturan di tikungan", "icon": "🚛", "color": Color(0.24, 0.78, 0.44), "accent": Color(0.62, 1.0, 0.74)},
	"formula": {"title": "Formula Apex", "subtitle": "Sasis jet aerodinamis kecepatan puncak", "icon": "🏁", "color": Color(0.74, 0.28, 1.0), "accent": Color(0.24, 0.92, 1.0)},
}

const ACC_VISUAL: Dictionary = {
	"acc_gt_wing": {"icon": "🪽", "color": Color(0.20, 0.28, 0.42), "accent": NEON},
	"acc_neon_glow": {"icon": "💡", "color": Color(0.14, 0.88, 1.0), "accent": MAGENTA},
	"acc_gold_rims": {"icon": "🛞", "color": GOLD, "accent": Color(1.0, 0.96, 0.68)},
	"acc_twin_turbo": {"icon": "🔥", "color": Color(1.0, 0.42, 0.14), "accent": Color(0.22, 0.88, 1.0)},
}

signal back_requested

var _active_mode: String = "all"
var _active_cat: String = "all"
var _page_idx: int = 0
var _selected_id: String = ""
var _vp_pill: VpBalancePill = null
var _status_lbl: Label = null
var _preview: Control = null
var _preview_badge_wrap: CenterContainer = null
var _preview_title_l: Label = null
var _preview_mode_l: Label = null
var _preview_desc_l: Label = null
var _preview_price_l: Label = null
var _preview_cta_wrap: VBoxContainer = null
var _grid_box: GridContainer = null
var _page_lbl: Label = null
var _page_prev_btn: Button = null
var _page_next_btn: Button = null
var _mode_btns: Dictionary = {}
var _tab_btns: Dictionary = {}
var _busy_item: String = ""
var _bgm_bar: HBoxContainer = null
var _bgm_mode_btn: Button = null
var _bgm_next_btn: Button = null
var _bgm_now_lbl: Label = null


# =========================================================================
# HELPER VEKTOR LOKAL (Aman diakses dari semua inner class tanpa class_name)
# =========================================================================
class Gfx:
	static func chamfer_poly(w: float, h: float, cut: float, inset: float = 2.0, top_pad: float = 0.0) -> PackedVector2Array:
		var c: float = minf(cut, minf(w, h) * 0.36)
		var l: float = inset
		var r: float = w - inset
		var t: float = inset + top_pad
		var b: float = h - inset
		return PackedVector2Array([
			Vector2(l + c, t),
			Vector2(r - c, t),
			Vector2(r, t + c),
			Vector2(r, b - c),
			Vector2(r - c, b),
			Vector2(l + c, b),
			Vector2(l, b - c),
			Vector2(l, t + c),
		])

	static func hex_poly(center: Vector2, r: float, rot_deg: float = -30.0) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(6):
			var a: float = deg_to_rad(60.0 * float(i) + rot_deg)
			pts.append(center + Vector2(cos(a), sin(a)) * r)
		return pts

	static func draw_star5(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		var r_in: float = r * 0.44
		for i in range(10):
			var ang: float = -PI * 0.5 + float(i) * (PI / 5.0)
			var rad: float = r if (i % 2 == 0) else r_in
			pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
		canvas.draw_colored_polygon(pts, col)

	static func draw_crown(canvas: CanvasItem, center: Vector2, r: float, fill_col: Color, hi_col: Color) -> void:
		var hw: float = r * 1.15
		var top_y: float = center.y - r * 0.78
		var mid_y: float = center.y + r * 0.04
		var bot_y: float = center.y + r * 0.66
		var body := PackedVector2Array([
			Vector2(center.x - hw * 0.78, bot_y),
			Vector2(center.x - hw, top_y + r * 0.28),
			Vector2(center.x - hw * 0.40, mid_y),
			Vector2(center.x, top_y),
			Vector2(center.x + hw * 0.40, mid_y),
			Vector2(center.x + hw, top_y + r * 0.28),
			Vector2(center.x + hw * 0.78, bot_y),
		])
		canvas.draw_colored_polygon(body, fill_col)
		var facet := PackedVector2Array([
			Vector2(center.x, top_y),
			Vector2(center.x + hw * 0.40, mid_y),
			Vector2(center.x, bot_y),
			Vector2(center.x - hw * 0.40, mid_y),
		])
		canvas.draw_colored_polygon(facet, Color(hi_col.r, hi_col.g, hi_col.b, 0.50))
		canvas.draw_line(
			Vector2(center.x - hw * 0.78, bot_y + r * 0.14),
			Vector2(center.x + hw * 0.78, bot_y + r * 0.14),
			hi_col,
			maxf(1.5, r * 0.16),
			true
		)

	static func draw_trophy(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var cup := PackedVector2Array([
			Vector2(center.x - r * 0.60, center.y - r * 0.62),
			Vector2(center.x + r * 0.60, center.y - r * 0.62),
			Vector2(center.x + r * 0.38, center.y + r * 0.12),
			Vector2(center.x - r * 0.38, center.y + r * 0.12),
		])
		canvas.draw_colored_polygon(cup, col)
		canvas.draw_arc(Vector2(center.x - r * 0.56, center.y - r * 0.30), r * 0.24, PI * 0.5, PI * 1.5, 10, col, 1.8, true)
		canvas.draw_arc(Vector2(center.x + r * 0.56, center.y - r * 0.30), r * 0.24, -PI * 0.5, PI * 0.5, 10, col, 1.8, true)
		canvas.draw_line(Vector2(center.x, center.y + r * 0.10), Vector2(center.x, center.y + r * 0.50), col, 2.4, true)
		canvas.draw_line(Vector2(center.x - r * 0.42, center.y + r * 0.56), Vector2(center.x + r * 0.42, center.y + r * 0.56), col.lightened(0.28), 2.6, true)

	static func draw_check(canvas: CanvasItem, center: Vector2, r: float, col: Color, width: float = 2.4) -> void:
		var p1: Vector2 = center + Vector2(-r * 0.66, r * 0.04)
		var p2: Vector2 = center + Vector2(-r * 0.14, r * 0.56)
		var p3: Vector2 = center + Vector2(r * 0.72, -r * 0.52)
		canvas.draw_line(p1, p2, col, width, true)
		canvas.draw_line(p2, p3, col, width, true)

	static func draw_lock(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var bw: float = r * 1.12
		var bh: float = r * 0.86
		var body_rect := Rect2(Vector2(center.x - bw * 0.5, center.y - r * 0.08), Vector2(bw, bh))
		canvas.draw_arc(Vector2(center.x, center.y - r * 0.14), r * 0.38, PI, TAU, 14, col, 1.8, true)
		canvas.draw_rect(body_rect, Color(col.r, col.g, col.b, 0.25), true)
		canvas.draw_rect(body_rect, col, false, 1.6)
		canvas.draw_circle(Vector2(center.x, center.y + r * 0.34), maxf(1.2, r * 0.14), col)

	static func draw_refresh(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var rad: float = r * 0.78
		canvas.draw_arc(center, rad, -PI * 0.82, PI * 0.72, 20, col, 2.2, true)
		var tip: Vector2 = center + Vector2(cos(-PI * 0.82), sin(-PI * 0.82)) * rad
		var head := PackedVector2Array([
			tip + Vector2(-r * 0.14, -r * 0.30),
			tip + Vector2(r * 0.34, -r * 0.04),
			tip + Vector2(-r * 0.16, r * 0.24),
		])
		canvas.draw_colored_polygon(head, col)

	static func draw_double_chevron(canvas: CanvasItem, center: Vector2, r: float, dir: float, col: Color) -> void:
		var offs: Array = [-r * 0.30, r * 0.26]
		for ox in offs:
			var cx: float = center.x + float(ox)
			canvas.draw_line(Vector2(cx - dir * r * 0.28, center.y - r * 0.54), Vector2(cx + dir * r * 0.26, center.y), col, 2.5, true)
			canvas.draw_line(Vector2(cx + dir * r * 0.26, center.y), Vector2(cx - dir * r * 0.28, center.y + r * 0.54), col, 2.5, true)

	static func draw_gem(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(-r * 0.52, -r * 0.78),
			center + Vector2(r * 0.52, -r * 0.78),
			center + Vector2(r * 0.92, -r * 0.18),
			center + Vector2(0.0, r * 0.92),
			center + Vector2(-r * 0.92, -r * 0.18),
		])
		canvas.draw_colored_polygon(pts, col)
		var hi := PackedVector2Array([
			center + Vector2(-r * 0.52, -r * 0.78),
			center + Vector2(r * 0.52, -r * 0.78),
			center + Vector2(0.0, -r * 0.18),
		])
		canvas.draw_colored_polygon(hi, Color(1.0, 1.0, 1.0, 0.42))
		var loop := pts.duplicate(); loop.append(pts[0])
		canvas.draw_polyline(loop, col.lightened(0.35), 1.6, true)


# =========================================================================
# IKON VEKTOR RINGAN
# =========================================================================
class VectorIcon extends Control:
	var kind: String = "gem"
	var accent: Color = Color(1.0, 1.0, 1.0)
	var accent_hi: Color = Color(1.0, 0.96, 0.72)

	func _init(icon_kind: String, col: Color, sz: Vector2 = Vector2(20, 20), hi: Color = Color(1.0, 0.96, 0.72)) -> void:
		kind = icon_kind
		accent = col
		accent_hi = hi
		custom_minimum_size = sz
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		if kind == "back":
			draw_circle(c, r * 0.98, Color(accent.r, accent.g, accent.b, 0.22))
			draw_arc(c, r * 0.98, 0.0, TAU, 22, Color(accent.r, accent.g, accent.b, 0.86), 1.6, true)
			Gfx.draw_double_chevron(self, c, r * 0.62, -1.0, Color(0.96, 0.99, 1.0))
		elif kind == "refresh":
			Gfx.draw_refresh(self, c, r, accent)
		elif kind == "trophy":
			Gfx.draw_trophy(self, c, r, accent)
		elif kind == "crown":
			Gfx.draw_crown(self, c, r, accent, accent_hi)
		elif kind == "check":
			Gfx.draw_check(self, c, r, accent, 2.5)
		elif kind == "lock":
			Gfx.draw_lock(self, c, r, accent)
		elif kind == "gem":
			Gfx.draw_gem(self, c, r, accent)
		elif kind == "hexstar":
			var hex := Gfx.hex_poly(c, r * 0.96, -30.0)
			var loop := hex.duplicate(); loop.append(hex[0])
			draw_colored_polygon(hex, Color(accent.r, accent.g, accent.b, 0.20))
			draw_polyline(loop, accent, 1.7, true)
			Gfx.draw_star5(self, c, r * 0.48, accent.lightened(0.32))
		else:
			Gfx.draw_star5(self, c, r, accent)


# =========================================================================
# TOMBOL AKSI CYBER CHAMFERED
# =========================================================================
class CyberActionBtn extends Button:
	var accent: Color = NEON
	var icon_kind: String = ""
	var label_text: String = ""
	var font_sz: int = 14
	var muted_mode: bool = false
	var _lbl: Label = null

	func _init(
		txt: String,
		col: Color,
		ico: String = "",
		sz: Vector2 = Vector2(132, 44),
		fsize: int = 14,
		is_muted: bool = false
	) -> void:
		label_text = txt
		accent = col
		icon_kind = ico
		font_sz = fsize
		muted_mode = is_muted
		custom_minimum_size = sz
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		if icon_kind != "":
			var ic_col: Color = Color(0.62, 0.74, 0.88) if muted_mode else (accent.lightened(0.45) if icon_kind == "back" else Color(0.98, 0.99, 1.0))
			var ic_sz: Vector2 = Vector2(24, 24) if icon_kind == "back" else Vector2(16, 16)
			hb.add_child(VectorIcon.new(icon_kind, ic_col, ic_sz))

		_lbl = UiTheme.label(label_text, font_sz, Color(0.66, 0.78, 0.92) if muted_mode else Color(0.98, 0.99, 1.0), 4)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var hov: bool = is_hovered() and not disabled
		var prs: bool = button_pressed and not disabled
		var cut: float = minf(12.0, h * 0.28)
		var poly := Gfx.chamfer_poly(w, h, cut, 2.0, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])

		var bg: Color
		var bd: Color
		if muted_mode or disabled:
			bg = Color(accent.r * 0.14 + 0.03, accent.g * 0.16 + 0.06, accent.b * 0.18 + 0.12, 0.84)
			bd = Color(accent.r, accent.g, accent.b, 0.52)
		else:
			var base_bg := Color(accent.r * 0.24 + 0.04, accent.g * 0.28 + 0.06, accent.b * 0.36 + 0.10, 0.95)
			bg = base_bg.lightened(0.16 if prs else (0.10 if hov else 0.0))
			bd = accent.lightened(0.24 if hov else 0.08)

		if not (muted_mode or disabled):
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38 if hov else 0.22), 7.0 if hov else 5.0, true)
		draw_colored_polygon(poly, bg)
		if not (muted_mode or disabled):
			var sheen := PackedVector2Array([
				Vector2(2.0 + cut, 3.0),
				Vector2(w - 2.0 - cut, 3.0),
				Vector2(w - 4.0, h * 0.44),
				Vector2(4.0, h * 0.44),
			])
			draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.12 if hov else 0.08))
		draw_polyline(loop, bd, 2.2 if not (muted_mode or disabled) else 1.5, true)


# =========================================================================
# BANNER HEADER TENGAH: VICTORY SHOP BERMAHKOTA EMAS
# =========================================================================
class ShopHeaderBanner extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(420, 62)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 1)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vb)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 9)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(row)

		row.add_child(VectorIcon.new("crown", GOLD, Vector2(32, 28), Color(1.0, 0.96, 0.74)))

		var l_v := UiTheme.label("VICTORY", 26, Color(0.97, 0.99, 1.0), 6)
		LobbyKit.slant(l_v)
		l_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_v)

		var l_s := UiTheme.label("SHOP", 26, GOLD, 6)
		LobbyKit.slant(l_s)
		l_s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_s)

		var sub := UiTheme.label("PLAY · EARN · UPGRADE", 11, Color(0.86, 0.95, 1.0), 3)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 140.0 or h < 36.0:
			return
		var cx: float = w * 0.5
		var half_top: float = minf(w * 0.48, 276.0)
		var half_bot: float = half_top - 34.0
		var wing := PackedVector2Array([
			Vector2(cx - half_top, 4.0),
			Vector2(cx + half_top, 4.0),
			Vector2(cx + half_bot, h - 4.0),
			Vector2(cx - half_bot, h - 4.0),
		])
		draw_colored_polygon(wing, Color(0.03, 0.08, 0.22, 0.86))
		var top_glaze := PackedVector2Array([
			Vector2(cx - half_top + 6.0, 5.0),
			Vector2(cx + half_top - 6.0, 5.0),
			Vector2(cx + half_top - 16.0, h * 0.46),
			Vector2(cx - half_top + 16.0, h * 0.46),
		])
		draw_colored_polygon(top_glaze, Color(0.10, 0.44, 0.88, 0.22))

		var loop := wing.duplicate(); loop.append(wing[0])
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.92), 2.0, true)

		# Sayap diagonal emas kiri & kanan
		draw_line(Vector2(cx - half_top - 18.0, 12.0), Vector2(cx - half_bot - 12.0, h - 8.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.88), 2.8, true)
		draw_line(Vector2(cx + half_top + 18.0, 12.0), Vector2(cx + half_bot + 12.0, h - 8.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.88), 2.8, true)

		var ty: float = h - 13.0
		for i in range(4):
			var dx: float = float(i) * 7.0
			draw_line(Vector2(cx - half_bot + 18.0 + dx, ty + 4.0), Vector2(cx - half_bot + 24.0 + dx, ty - 3.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.78), 2.0, true)
			draw_line(Vector2(cx + half_bot - 18.0 - dx, ty + 4.0), Vector2(cx + half_bot - 24.0 - dx, ty - 3.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.78), 2.0, true)


# =========================================================================
# PIL SALDO VP EMAS CHAMFERED
# =========================================================================
class VpBalancePill extends PanelContainer:
	var _lbl: Label = null

	func _init() -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 7
		emp.content_margin_bottom = 7
		add_theme_stylebox_override("panel", emp)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 7)
		add_child(hb)

		hb.add_child(VectorIcon.new("trophy", GOLD, Vector2(18, 18)))
		_lbl = UiTheme.label("0 VP", 15, Color(1.0, 0.94, 0.68), 4)
		LobbyKit.slant(_lbl)
		hb.add_child(_lbl)

	func set_vp(val: int) -> void:
		if _lbl != null:
			_lbl.text = "%d VP" % val

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 10.0, 1.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.18, 0.12, 0.03, 0.92))
		draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.30), 5.5, true)
		draw_polyline(loop, GOLD.lightened(0.16), 1.8, true)


# =========================================================================
# BINGKAI KIRI SHOWCASE BUDDY (CYBER-GLASS + ARMOR SUDUT EMAS)
# =========================================================================
class BuddyShowcaseFrame extends PanelContainer:
	func _init() -> void:
		custom_minimum_size = Vector2(342, 0)
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 12
		emp.content_margin_bottom = 12
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 30.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 16.0, 2.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.02, 0.07, 0.20, 0.84))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.5, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.82), 2.0, true)

		# Armor sudut emas kanan atas & kiri bawah (senada dengan SeasonProgressPage)
		var tr_arm := PackedVector2Array([
			Vector2(w - 76.0, 2.5),
			Vector2(w - 18.5, 2.5),
			Vector2(w - 2.5, 18.5),
			Vector2(w - 2.5, 64.0),
		])
		draw_polyline(tr_arm, Color(GOLD.r, GOLD.g, GOLD.b, 0.36), 6.5, true)
		draw_polyline(tr_arm, Color(1.0, 0.88, 0.38, 0.96), 3.4, true)

		var bl_arm := PackedVector2Array([
			Vector2(2.5, h - 64.0),
			Vector2(2.5, h - 18.5),
			Vector2(18.5, h - 2.5),
			Vector2(76.0, h - 2.5),
		])
		draw_polyline(bl_arm, Color(GOLD.r, GOLD.g, GOLD.b, 0.36), 6.5, true)
		draw_polyline(bl_arm, Color(1.0, 0.84, 0.24, 0.95), 3.4, true)


# =========================================================================
# BINGKAI KANAN KATALOG (HUD CYAN-KE-MAGENTA + VENT TECH)
# =========================================================================
class ShopCatalogFrame extends PanelContainer:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 12
		emp.content_margin_bottom = 14
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 40.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 16.0, 2.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.02, 0.07, 0.20, 0.82))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 8.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.84), 2.2, true)

		var br_acc := PackedVector2Array([
			Vector2(maxf(w * 0.68, w - 250.0), h - 2.5),
			Vector2(w - 18.5, h - 2.5),
			Vector2(w - 2.5, h - 18.5),
			Vector2(w - 2.5, maxf(h * 0.56, h - 110.0)),
		])
		draw_polyline(br_acc, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.38), 8.5, true)
		draw_polyline(br_acc, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.96), 2.8, true)

		for i in range(4):
			var vx: float = w - 82.0 + float(i) * 12.0
			draw_line(Vector2(vx, h - 3.0), Vector2(vx + 7.0, h - 10.0), Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.76), 2.2, true)


# =========================================================================
# TAB KATEGORI HEKSAGONAL (FINISH / TOPI / JEJAK / SELEBRASI)
# =========================================================================
class HexTabBtn extends Button:
	var accent: Color = GOLD
	var is_active: bool = false
	var _lbl: Label = null

	func _init(txt: String, col: Color = GOLD) -> void:
		accent = col
		custom_minimum_size = Vector2(0, 42)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cc)

		_lbl = UiTheme.label(txt, 13, Color(0.96, 0.99, 1.0), 4)
		LobbyKit.slant(_lbl)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_active(active: bool) -> void:
		is_active = active
		if _lbl != null:
			_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88) if active else Color(0.72, 0.84, 0.98))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 12.0:
			return
		var hov: bool = is_hovered()
		var cut: float = 11.0
		var poly := PackedVector2Array([
			Vector2(cut, 2.0),
			Vector2(w - cut, 2.0),
			Vector2(w - 2.0, h * 0.5),
			Vector2(w - cut, h - 2.0),
			Vector2(cut, h - 2.0),
			Vector2(2.0, h * 0.5),
		])
		var loop := poly.duplicate(); loop.append(poly[0])
		if is_active:
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38), 6.5, true)
			draw_colored_polygon(poly, Color(accent.r * 0.28 + 0.05, accent.g * 0.22 + 0.05, accent.b * 0.14 + 0.04, 0.96))
			draw_line(Vector2(cut + 8.0, 3.0), Vector2(w - cut - 8.0, 3.0), Color(1.0, 0.98, 0.78, 0.90), 2.2, true)
			draw_polyline(loop, accent.lightened(0.24), 2.2, true)
		else:
			draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, 0.88 if hov else 0.76))
			draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.65 if hov else 0.38), 1.5, true)


# =========================================================================
# LENCANA SWATCH HEKSAGONAL UNTUK SETIAP ITEM SHOP
# =========================================================================
class HexSwatchBadge extends Control:
	var fill_col: Color = COPPER
	var rim_col: Color = GOLD

	func _init(bg: Color, acc: Color, icon_txt: String) -> void:
		fill_col = bg
		rim_col = acc
		custom_minimum_size = Vector2(56, 56)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cc)

		var ic := UiTheme.label(icon_txt, 22, Color(1.0, 1.0, 1.0), 4)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(ic)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		var hex := Gfx.hex_poly(c, r, -30.0)
		var hex_in := Gfx.hex_poly(c, r * 0.82, -30.0)
		var loop := hex.duplicate(); loop.append(hex[0])
		draw_circle(c, r * 1.18, Color(rim_col.r, rim_col.g, rim_col.b, 0.22))
		draw_colored_polygon(hex, fill_col.darkened(0.18))
		draw_colored_polygon(hex_in, fill_col)
		draw_polyline(loop, Color(rim_col.r, rim_col.g, rim_col.b, 0.42), 5.0, true)
		draw_polyline(loop, rim_col.lightened(0.24), 2.2, true)


# =========================================================================
# KARTU BARIS ITEM SHOP CHAMFERED CYBER-GLASS
# =========================================================================
class ShopItemRowFrame extends PanelContainer:
	var border_col: Color = NEON
	var glow_strong: bool = false

	func _init(bd_col: Color, strong: bool = false) -> void:
		border_col = bd_col
		glow_strong = strong
		custom_minimum_size = Vector2(0, 76)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 12
		emp.content_margin_right = 12
		emp.content_margin_top = 8
		emp.content_margin_bottom = 8
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 20.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 12.0, 1.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		var bg := Color(border_col.r * 0.14 + 0.03, border_col.g * 0.16 + 0.06, border_col.b * 0.18 + 0.14, 0.92) if glow_strong else Color(0.03, 0.09, 0.22, 0.86)
		draw_colored_polygon(poly, bg)
		draw_line(Vector2(18.0, 2.5), Vector2(w - 18.0, 2.5), Color(border_col.r, border_col.g, border_col.b, 0.34), 1.5, true)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.32 if glow_strong else 0.18), 5.5, true)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.94 if glow_strong else 0.68), 1.8, true)


# =========================================================================
# PIL RINGKASAN LOADOUT KIRI
# =========================================================================
class LoadoutPill extends PanelContainer:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 10
		emp.content_margin_right = 10
		emp.content_margin_top = 4
		emp.content_margin_bottom = 4
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 16.0 or h < 10.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 7.0, 1.0, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, 0.82))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.42), 1.2, true)


# =========================================================================
# PRATINJAU VEKTOR 2D CUP TIP BUDDY + RADAR HEKSAGONAL HOLOGRAFIK
# =========================================================================
class BuddyPreviewCanvas extends Control:
	var loadout: Dictionary = BuddyCosmetics.DEFAULT_LOADOUT.duplicate(true)
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(280, 255)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func set_loadout(ld: Dictionary) -> void:
		loadout = BuddyCosmetics.sanitize_loadout(ld)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 40.0 or sz.y < 40.0:
			return
		var cx: float = sz.x * 0.5
		var bob: float = sin(_t * 3.1) * 4.5
		var base_y: float = sz.y * 0.78

		var finish_id: String = String(loadout.get("finish", "finish_copper"))
		var hat_id: String = String(loadout.get("hat", "hat_none"))
		var trail_id: String = String(loadout.get("trail", "trail_none"))
		var celeb_id: String = String(loadout.get("celeb", "celeb_classic"))

		var fin_item: Dictionary = BuddyCosmetics.get_item(finish_id)
		var body_col: Color = fin_item.get("color", Color(0.83, 0.45, 0.21))
		var body_hi: Color = fin_item.get("accent", Color(1.0, 0.74, 0.45))
		var celeb_d: Dictionary = BuddyCosmetics.celeb_theme(celeb_id)
		var accent_col: Color = celeb_d.get("accent", Color(1.0, 0.84, 0.18))
		var rim_col: Color = celeb_d.get("rim", Color(0.20, 0.90, 1.0))

		# 1. Cincin radar heksagonal holografik + aura panggung belakang
		var bg_c := Vector2(cx, sz.y * 0.46)
		var hex_r: float = minf(sz.x, sz.y) * 0.42
		var hex_outer := Gfx.hex_poly(bg_c, hex_r, -30.0 + _t * 6.0)
		var hex_o_loop := hex_outer.duplicate(); hex_o_loop.append(hex_outer[0])
		draw_polyline(hex_o_loop, Color(rim_col.r, rim_col.g, rim_col.b, 0.22), 1.6, true)
		var hex_inner := Gfx.hex_poly(bg_c, hex_r * 0.74, -30.0 - _t * 9.0)
		var hex_i_loop := hex_inner.duplicate(); hex_i_loop.append(hex_inner[0])
		draw_polyline(hex_i_loop, Color(accent_col.r, accent_col.g, accent_col.b, 0.18), 1.4, true)

		draw_circle(Vector2(cx, sz.y * 0.48), minf(sz.x, sz.y) * 0.40, Color(accent_col.r, accent_col.g, accent_col.b, 0.11))
		draw_circle(Vector2(cx, sz.y * 0.48), minf(sz.x, sz.y) * 0.28, Color(rim_col.r, rim_col.g, rim_col.b, 0.12))
		for s_i in range(6):
			var sa: float = _t * 0.9 + TAU * float(s_i) / 6.0
			var sr: float = 86.0 + sin(_t * 2.2 + float(s_i)) * 8.0
			var sp := Vector2(cx + cos(sa) * sr, sz.y * 0.46 + sin(sa) * (sr * 0.62))
			draw_circle(sp, 3.0 if s_i % 2 == 0 else 2.2, Color(accent_col.r, accent_col.g, accent_col.b, 0.55))

		# 2. Podium + efek trail animasi di pijakan kaki
		draw_set_transform(Vector2(cx, base_y + 16.0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 88.0, Color(0.05, 0.11, 0.24, 0.90))
		draw_arc(Vector2.ZERO, 84.0, 0.0, TAU, 36, Color(rim_col.r, rim_col.g, rim_col.b, 0.85), 4.0)
		if trail_id == "trail_holo":
			var pulse_r: float = 52.0 + fmod(_t * 48.0, 44.0)
			var p_alpha: float = clampf(1.0 - (pulse_r - 52.0) / 44.0, 0.0, 1.0)
			draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 32, Color(0.14, 0.94, 1.0, p_alpha * 0.9), 4.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if trail_id == "trail_sparks" or trail_id == "trail_solar":
			var sp_col: Color = Color(1.0, 0.86, 0.22) if trail_id == "trail_solar" else Color(1.0, 0.54, 0.14)
			for k in range(7):
				var prog: float = fmod(_t * 1.4 + float(k) * 0.19, 1.0)
				var px: float = cx - 58.0 + float(k) * 19.0 + sin(_t * 4.0 + float(k)) * 5.0
				var py: float = base_y + 12.0 - prog * 44.0
				var sz_p: float = (1.0 - prog) * 6.0 + 1.5
				draw_rect(Rect2(px - sz_p * 0.5, py - sz_p * 0.5, sz_p, sz_p), Color(sp_col.r, sp_col.g, sp_col.b, 1.0 - prog))

		# 3. Kaki pendek + sepatu biru
		var by: float = base_y + bob
		for sx in [-22.0, 22.0]:
			draw_rect(Rect2(cx + sx - 10.0, by - 14.0, 20.0, 18.0), body_col.darkened(0.14))
			draw_circle(Vector2(cx + sx, by + 6.0), 14.0, Color(0.09, 0.22, 0.54))
			draw_rect(Rect2(cx + sx - 14.0, by + 10.0, 28.0, 7.0), Color(0.08, 0.10, 0.15))

		# 4. Lengan kiri & kanan mengikuti finish
		for sx in [-56.0, 56.0]:
			draw_rect(Rect2(cx + sx - 12.0, by - 78.0, 24.0, 20.0), Color(0.09, 0.22, 0.54))
			draw_rect(Rect2(cx + sx - 9.0, by - 60.0, 18.0, 34.0), body_col)
			draw_circle(Vector2(cx + sx, by - 22.0), 12.0, Color(0.09, 0.22, 0.54))

		# 5. Badan & kubah Cup Tip (silinder + kubah atas) sesuai finish aktif
		var body_w: float = 96.0
		var body_h: float = 114.0
		var body_top: float = by - 126.0
		draw_circle(Vector2(cx, body_top), body_w * 0.5, body_col)
		draw_rect(Rect2(cx - body_w * 0.5, body_top, body_w, body_h), body_col)
		draw_rect(Rect2(cx - body_w * 0.34, body_top - 10.0, 16.0, body_h + 6.0), Color(body_hi.r, body_hi.g, body_hi.b, 0.42))
		draw_circle(Vector2(cx - 18.0, body_top - 18.0), 13.0, Color(body_hi.r, body_hi.g, body_hi.b, 0.38))
		if finish_id == "finish_plasma":
			draw_arc(Vector2(cx, body_top), body_w * 0.52, PI, TAU, 24, Color(0.58, 0.28, 1.0, 0.85), 3.5)

		# 6. Cincin baju tim biru + garis neon cyan
		draw_rect(Rect2(cx - body_w * 0.5 - 3.0, by - 66.0, body_w + 6.0, 52.0), Color(0.09, 0.22, 0.54))
		draw_rect(Rect2(cx - body_w * 0.5 - 3.0, by - 44.0, body_w + 6.0, 6.0), Color(0.16, 0.92, 1.0))
		draw_rect(Rect2(cx - 15.0, by - 60.0, 30.0, 12.0), Color(0.86, 0.90, 0.96))

		# 7. Ikat kepala + headphone
		draw_rect(Rect2(cx - body_w * 0.5 - 2.0, body_top - 10.0, body_w + 4.0, 16.0), Color(0.09, 0.22, 0.54))
		for sx in [-52.0, 52.0]:
			draw_rect(Rect2(cx + sx - 8.0, body_top - 18.0, 16.0, 32.0), Color(0.10, 0.12, 0.18))
			draw_rect(Rect2(cx + sx - 4.0, body_top - 12.0, 8.0, 20.0), Color(0.16, 0.92, 1.0))

		# 8. Mata ekspresif + alis + senyum
		for sx in [-18.0, 18.0]:
			draw_circle(Vector2(cx + sx, body_top + 24.0), 12.0, Color(0.98, 0.99, 1.0))
			draw_circle(Vector2(cx + sx, body_top + 25.0), 6.5, Color(0.08, 0.10, 0.15))
			draw_circle(Vector2(cx + sx - 2.5, body_top + 22.0), 2.3, Color(1, 1, 1))
		draw_line(Vector2(cx - 28.0, body_top + 8.0), Vector2(cx - 8.0, body_top + 12.0), Color(0.08, 0.10, 0.15), 4.0)
		draw_line(Vector2(cx + 28.0, body_top + 8.0), Vector2(cx + 8.0, body_top + 12.0), Color(0.08, 0.10, 0.15), 4.0)
		draw_arc(Vector2(cx, body_top + 38.0), 10.0, 0.25, PI - 0.25, 14, Color(0.08, 0.10, 0.15), 3.2)

		# 9. Aksesori Kepala (hat)
		if hat_id == "hat_visor":
			draw_rect(Rect2(cx - 46.0, body_top - 22.0, 92.0, 28.0), Color(0.10, 0.14, 0.22))
			draw_rect(Rect2(cx - 38.0, body_top - 16.0, 76.0, 14.0), Color(0.14, 0.94, 1.0))
		elif hat_id == "hat_hardhat":
			draw_circle(Vector2(cx, body_top - 26.0), 46.0, Color(1.0, 0.78, 0.08))
			draw_rect(Rect2(cx - 56.0, body_top - 28.0, 112.0, 11.0), Color(0.95, 0.70, 0.05))
			draw_rect(Rect2(cx - 12.0, body_top - 42.0, 24.0, 14.0), Color(0.12, 0.15, 0.20))
			draw_circle(Vector2(cx, body_top - 35.0), 5.5, Color(0.95, 1.0, 0.90))
		elif hat_id == "hat_crown":
			var cy_base: float = body_top - 42.0
			var pts := PackedVector2Array([
				Vector2(cx - 34.0, cy_base),
				Vector2(cx - 38.0, cy_base - 26.0),
				Vector2(cx - 16.0, cy_base - 12.0),
				Vector2(cx, cy_base - 34.0),
				Vector2(cx + 16.0, cy_base - 12.0),
				Vector2(cx + 38.0, cy_base - 26.0),
				Vector2(cx + 34.0, cy_base),
			])
			draw_colored_polygon(pts, Color(1.0, 0.82, 0.16))
			draw_polyline(pts, Color(1.0, 0.95, 0.62), 2.0, true)
			draw_circle(Vector2(cx, cy_base - 9.0), 5.5, Color(0.16, 0.95, 1.0))


# =========================================================================
# TOMBOL SIDEBAR MODE GAME (KIRI — GAYA VICTORY SHOP)
# =========================================================================
class ModeSidebarBtn extends Button:
	var accent: Color = NEON
	var is_active: bool = false
	var _title_l: Label = null
	var _sub_l: Label = null

	func _init(ico: String, title_txt: String, sub_txt: String, col: Color) -> void:
		accent = col
		custom_minimum_size = Vector2(0, 52)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		var pad := MarginContainer.new()
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", 10)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_top", 5)
		pad.add_theme_constant_override("margin_bottom", 5)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pad)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_BEGIN
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(hb)

		var ico_l := UiTheme.label(ico, 20, Color(1, 1, 1), 3)
		ico_l.custom_minimum_size = Vector2(26, 0)
		ico_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ico_l)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 0)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(vb)

		_title_l = UiTheme.label(title_txt, 13, Color(0.98, 0.99, 1.0), 4)
		LobbyKit.slant(_title_l)
		_title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(_title_l)

		_sub_l = UiTheme.label(sub_txt, 10, Color(0.72, 0.86, 1.0), 2)
		_sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(_sub_l)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_active(active: bool) -> void:
		is_active = active
		if _title_l != null:
			_title_l.add_theme_color_override("font_color", Color(1.0, 0.98, 0.86) if active else Color(0.84, 0.92, 1.0))
		if _sub_l != null:
			_sub_l.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56) if active else Color(0.58, 0.74, 0.92))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 20.0:
			return
		var hov: bool = is_hovered()
		var poly := Gfx.chamfer_poly(w, h, 10.0, 2.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		if is_active:
			draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.35), 6.0, true)
			draw_colored_polygon(poly, Color(0.32, 0.21, 0.04, 0.96))
			var glaze := Gfx.chamfer_poly(w, h * 0.48, 9.0, 3.0)
			draw_colored_polygon(glaze, Color(GOLD.r, GOLD.g, GOLD.b, 0.16))
			draw_polyline(loop, GOLD.lightened(0.22), 2.2, true)
			draw_rect(Rect2(4.0, 9.0, 3.5, h - 18.0), GOLD, true)
		else:
			draw_colored_polygon(poly, Color(0.03, 0.08, 0.20, 0.90 if hov else 0.78))
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.72 if hov else 0.36), 1.5, true)


# =========================================================================
# KARTU ITEM GRID (2x3 / HALAMAN) — KLIK UNTUK PREVIEW, TOMBOL UNTUK AKSI
# =========================================================================
class ShopGridCard extends PanelContainer:
	var border_col: Color = NEON
	var is_selected: bool = false
	var glow_on: bool = false

	func _init(col: Color, selected: bool, glow: bool) -> void:
		border_col = col
		is_selected = selected
		glow_on = glow
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		add_theme_stylebox_override("panel", sb)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 11.0, 2.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		if is_selected:
			draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.42), 7.0, true)
		elif glow_on:
			draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.22), 5.0, true)
		draw_colored_polygon(poly, Color(0.04, 0.11, 0.26, 0.95) if is_selected else Color(0.025, 0.068, 0.165, 0.92))
		var top_g := Gfx.chamfer_poly(w, h * 0.42, 10.0, 3.0)
		draw_colored_polygon(top_g, Color(border_col.r, border_col.g, border_col.b, 0.14 if is_selected else 0.07))
		var rim_c: Color = GOLD.lightened(0.18) if is_selected else Color(border_col.r, border_col.g, border_col.b, 0.84)
		draw_polyline(loop, rim_c, 2.4 if is_selected else 1.6, true)


# =========================================================================
# LIFECYCLE & LAYOUT UTAMA (3 KOLOM: MODE KIRI · GRID+PAGE TENGAH · PREVIEW KANAN)
# =========================================================================
func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_build_ui()
	_connect_signals()
	refresh()

func _build_ui() -> void:
	# 1. HEADER CYBER-ESPORTS
	var head := HBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	add_child(head)

	var back_btn := CyberActionBtn.new("KEMBALI", NEON, "back", Vector2(132, 44), 14, false)
	back_btn.pressed.connect(func(): back_requested.emit())
	head.add_child(back_btn)

	head.add_child(ShopHeaderBanner.new())

	var right_hb := HBoxContainer.new()
	right_hb.alignment = BoxContainer.ALIGNMENT_END
	right_hb.add_theme_constant_override("separation", 8)
	head.add_child(right_hb)

	_vp_pill = VpBalancePill.new()
	right_hb.add_child(_vp_pill)

	var sync_b := CyberActionBtn.new("SINKRON", NEON, "refresh", Vector2(120, 44), 13, false)
	sync_b.pressed.connect(_on_sync_pressed)
	right_hb.add_child(sync_b)

	# 2. BODY 3 KOLOM: SIDEBAR MODE (KIRI) · KATALOG GRID + PAGE (TENGAH) · PREVIEW ITEM (KANAN)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	add_child(body)

	# --- KOLOM KIRI: PILIH MODE GAME ---
	var mode_panel := ShopCatalogFrame.new()
	mode_panel.size_flags_horizontal = Control.SIZE_FILL
	mode_panel.custom_minimum_size = Vector2(182, 0)
	body.add_child(mode_panel)

	var mode_vb := VBoxContainer.new()
	mode_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mode_vb.add_theme_constant_override("separation", 6)
	mode_panel.add_child(mode_vb)

	var mode_hdr := UiTheme.label("PILIH MODE GAME", 12, NEON, 3)
	LobbyKit.slant(mode_hdr)
	mode_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mode_vb.add_child(mode_hdr)

	var mode_sc := ScrollContainer.new()
	mode_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mode_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mode_vb.add_child(mode_sc)

	var mode_list := VBoxContainer.new()
	mode_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_list.add_theme_constant_override("separation", 6)
	mode_sc.add_child(mode_list)

	for mt in MODE_TABS:
		var mid: String = String(mt["id"])
		var mb := ModeSidebarBtn.new(String(mt["icon"]), String(mt["title"]), String(mt["sub"]), mt["col"])
		var cap_m: String = mid
		mb.pressed.connect(func(): _select_mode(cap_m))
		mode_list.add_child(mb)
		_mode_btns[cap_m] = mb

	# --- KOLOM TENGAH: TAB KATEGORI ITEM + GRID 3x2 + PAGINASI ---
	var center_card := ShopCatalogFrame.new()
	center_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_card.size_flags_stretch_ratio = 2.15
	body.add_child(center_card)

	var center_vb := VBoxContainer.new()
	center_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vb.add_theme_constant_override("separation", 8)
	center_card.add_child(center_vb)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	center_vb.add_child(tabs)

	for cat in ITEM_CATS:
		var cid: String = String(cat["id"])
		var tb := HexTabBtn.new(String(cat["label"]), GOLD)
		tb.custom_minimum_size = Vector2(0, 36)
		var cap_c: String = cid
		tb.pressed.connect(func(): _select_cat(cap_c))
		tabs.add_child(tb)
		_tab_btns[cap_c] = tb

	_bgm_bar = HBoxContainer.new()
	_bgm_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_bar.add_theme_constant_override("separation", 8)
	_bgm_bar.visible = false
	center_vb.add_child(_bgm_bar)

	_bgm_mode_btn = CyberActionBtn.new("MODE: BAWAAN", NEON, "", Vector2(185, 34), 11, false)
	_bgm_mode_btn.pressed.connect(func():
		var sfx_m: Node = _find_sfx()
		if sfx_m == null or not sfx_m.has_method("set_bgm_mode"):
			return
		var cur_m: String = String(sfx_m.call("get_bgm_mode")) if sfx_m.has_method("get_bgm_mode") else "map"
		var next_m: String = "playlist" if cur_m != "playlist" else "map"
		sfx_m.call("set_bgm_mode", next_m)
		_set_status("Mode musik: %s" % ("PLAYLIST SAYA" if next_m == "playlist" else "BAWAAN MAP"), NEON)
		_redraw_all()
	)
	_bgm_bar.add_child(_bgm_mode_btn)

	_bgm_next_btn = CyberActionBtn.new("NEXT ▶", GOLD, "", Vector2(96, 34), 11, false)
	_bgm_next_btn.pressed.connect(func():
		var sfx_n: Node = _find_sfx()
		if sfx_n != null and sfx_n.has_method("play_next_playlist_track"):
			var rn: Dictionary = sfx_n.call("play_next_playlist_track") as Dictionary
			_set_status("♪ Memutar: %s" % String(rn.get("title", "BGM")), EMERALD)
			_redraw_all()
	)
	_bgm_bar.add_child(_bgm_next_btn)

	_bgm_now_lbl = UiTheme.label("", 12, Color(0.84, 0.94, 1.0), 2)
	_bgm_now_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_now_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bgm_now_lbl.clip_text = true
	_bgm_bar.add_child(_bgm_now_lbl)

	_grid_box = GridContainer.new()
	_grid_box.columns = 3
	_grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_box.add_theme_constant_override("h_separation", 8)
	_grid_box.add_theme_constant_override("v_separation", 8)
	center_vb.add_child(_grid_box)

	# Bar Paginasi (< 1 / N >) + Status singkat
	var foot_hb := HBoxContainer.new()
	foot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	foot_hb.add_theme_constant_override("separation", 10)
	center_vb.add_child(foot_hb)

	_status_lbl = UiTheme.label("Kumpulkan VP & buka item eksklusif tiap mode!", 11, Color(0.76, 0.90, 1.0), 2)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status_lbl.clip_text = true
	foot_hb.add_child(_status_lbl)

	_page_prev_btn = CyberActionBtn.new("◀", NEON, "", Vector2(44, 34), 14, false)
	_page_prev_btn.pressed.connect(func(): _change_page(-1))
	foot_hb.add_child(_page_prev_btn)

	_page_lbl = UiTheme.label("1 / 1", 14, Color(1, 1, 1), 4)
	_page_lbl.custom_minimum_size = Vector2(64, 0)
	foot_hb.add_child(_page_lbl)

	_page_next_btn = CyberActionBtn.new("▶", NEON, "", Vector2(44, 34), 14, false)
	_page_next_btn.pressed.connect(func(): _change_page(1))
	foot_hb.add_child(_page_next_btn)

	# --- KOLOM KANAN: PREVIEW ITEM ---
	var preview_card := BuddyShowcaseFrame.new()
	preview_card.custom_minimum_size = Vector2(268, 0)
	preview_card.size_flags_stretch_ratio = 0.85
	body.add_child(preview_card)

	var prev_vb := VBoxContainer.new()
	prev_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prev_vb.add_theme_constant_override("separation", 6)
	preview_card.add_child(prev_vb)

	var prev_hdr := HBoxContainer.new()
	prev_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	prev_hdr.add_theme_constant_override("separation", 6)
	prev_vb.add_child(prev_hdr)
	prev_hdr.add_child(VectorIcon.new("crown", GOLD, Vector2(20, 18)))
	var prev_l := UiTheme.label("PREVIEW ITEM", 14, Color(0.98, 0.99, 1.0), 4)
	LobbyKit.slant(prev_l)
	prev_hdr.add_child(prev_l)

	# Stage preview (Buddy live 2D/3D atau Swatch besar untuk Racing/DLC)
	var stage_stack := Control.new()
	stage_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_stack.custom_minimum_size = Vector2(0, 178)
	prev_vb.add_child(stage_stack)

	_preview = BuddyPreviewCanvas.new()
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_stack.add_child(_preview)

	_preview_badge_wrap = CenterContainer.new()
	_preview_badge_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_badge_wrap.visible = false
	stage_stack.add_child(_preview_badge_wrap)

	_preview_mode_l = UiTheme.label("ALL MODES", 11, NEON, 2)
	prev_vb.add_child(_preview_mode_l)

	_preview_title_l = UiTheme.label("Pilih Item", 17, GOLD, 5)
	prev_vb.add_child(_preview_title_l)

	_preview_desc_l = UiTheme.label("Ketuk kartu item di tengah untuk melihat detail & pratinjau.", 12, Color(0.82, 0.92, 1.0), 2)
	_preview_desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc_l.custom_minimum_size = Vector2(0, 36)
	prev_vb.add_child(_preview_desc_l)

	_preview_price_l = UiTheme.label("", 13, EMERALD, 3)
	prev_vb.add_child(_preview_price_l)

	_preview_cta_wrap = VBoxContainer.new()
	_preview_cta_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_vb.add_child(_preview_cta_wrap)

func _connect_signals() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null:
		if rc.has_signal("shop_loaded") and not rc.shop_loaded.is_connected(_on_shop_loaded):
			rc.shop_loaded.connect(_on_shop_loaded)
		if rc.has_signal("item_purchased") and not rc.item_purchased.is_connected(_on_item_purchased):
			rc.item_purchased.connect(_on_item_purchased)
		if rc.has_signal("cosmetics_changed") and not rc.cosmetics_changed.is_connected(_on_cosmetics_changed):
			rc.cosmetics_changed.connect(_on_cosmetics_changed)
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_signal("dlc_updated") and not dlc.dlc_updated.is_connected(_redraw_all):
		dlc.dlc_updated.connect(_redraw_all)
	var sfx_sig: Node = _find_sfx()
	if sfx_sig != null and sfx_sig.has_signal("bgm_track_changed"):
		var cb_bgm := Callable(self, "_on_bgm_track_changed")
		if not sfx_sig.is_connected("bgm_track_changed", cb_bgm):
			sfx_sig.connect("bgm_track_changed", cb_bgm)

func refresh() -> void:
	_redraw_all()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("fetch_shop"):
		rc.fetch_shop()

func refresh_all() -> void:
	refresh()

func _on_sync_pressed() -> void:
	_set_status("Menyinkronkan saldo VP & inventaris...", NEON)
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("fetch_shop"):
		rc.fetch_shop()

func _select_mode(mode_id: String) -> void:
	_active_mode = mode_id
	_page_idx = 0
	_redraw_all()

func _select_cat(cat_id: String) -> void:
	_active_cat = cat_id
	_page_idx = 0
	_redraw_all()

func _change_page(delta: int) -> void:
	_page_idx = maxi(0, _page_idx + delta)
	_redraw_all()

func _set_status(msg: String, col: Color = Color(0.78, 0.90, 1.0)) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)

func _on_shop_loaded(ok: bool, _data: Dictionary) -> void:
	_busy_item = ""
	if ok:
		_set_status("Victory Shop tersinkron dengan server!", EMERALD)
	else:
		_set_status("Mode offline · katalog & loadout lokal aktif.", Color(0.98, 0.80, 0.36))
	_redraw_all()

func _on_item_purchased(ok: bool, _item_id: String, message: String) -> void:
	_busy_item = ""
	_set_status(message, EMERALD if ok else Color(1.0, 0.48, 0.42))
	_redraw_all()

func _on_cosmetics_changed(_loadout: Dictionary) -> void:
	_redraw_all()

# =========================================================================
# AGREGATOR KATALOG TERPADU (BUDDY + RACING + DLC)
# =========================================================================
func _collect_all_items(rc: Node, ld: Dictionary, srv_cat: Array) -> Array:
	var out: Array = []

	# 1. Kosmetik Buddy (Finishing, Kepala, Jejak, Selebrasi)
	for slot in BuddyCosmetics.SLOT_ORDER:
		var slot_s: String = String(slot)
		var equipped_id: String = String(ld.get(slot_s, ""))
		var modes_for_slot: Array = ["br", "tdm", "other"] if slot_s == "trail" else ["br", "tdm", "cupball", "other"]
		var badge_m: String = "ARENA / BR" if slot_s == "trail" else "ALL"
		var badge_col: Color = NEON if slot_s == "trail" else Color(0.32, 0.78, 1.0)
		for it in BuddyCosmetics.items_for_slot(slot_s, srv_cat):
			var iid: String = String(it["item_id"])
			var cost: int = maxi(0, int(it.get("cost_vp", 0)))
			var owned: bool = (cost <= 0) or (rc != null and rc.has_method("is_cosmetic_owned") and rc.is_cosmetic_owned(iid))
			out.append({
				"id": iid,
				"buy_id": iid,
				"kind": "buddy",
				"slot": slot_s,
				"cat": slot_s,
				"modes": modes_for_slot,
				"mode_badge": badge_m,
				"mode_col": badge_col,
				"title": String(it.get("title", iid)),
				"subtitle": String(it.get("subtitle", "")),
				"icon": String(it.get("icon", "✦")),
				"color": it.get("color", COPPER),
				"accent": it.get("accent", GOLD),
				"cost_vp": cost,
				"owned": owned,
				"equipped": (iid == equipped_id),
				"can_equip": true,
				"can_buy": (not owned) and cost > 0,
				"lock_hint": "",
				"lock_badge": "",
			})

	# 2. Mobil Eksklusif Cup Racing (RacingCatalog.CAR_LOCKS)
	for cid in RacingCatalog.CAR_LOCKS.keys():
		var car_id: String = String(cid)
		var li: Dictionary = RacingCatalog.get_lock_info("car", car_id)
		var meta: Dictionary = CAR_META.get(car_id, {"title": car_id.capitalize(), "subtitle": "Mobil balap eksklusif Cup Racing", "icon": "🏎️", "color": EMERALD, "accent": GOLD})
		var unlocked: bool = bool(li.get("unlocked", false))
		var cost: int = maxi(0, int(li.get("cost_vp", 0)))
		out.append({
			"id": "rc_car_" + car_id,
			"buy_id": String(li.get("buy_id", "rc_car_" + car_id)),
			"kind": "racing_car",
			"slot": "",
			"cat": "racing_gear",
			"modes": ["racing"],
			"mode_badge": "RACING ONLY",
			"mode_col": EMERALD,
			"title": String(meta["title"]),
			"subtitle": String(meta["subtitle"]),
			"icon": String(meta["icon"]),
			"color": meta["color"],
			"accent": meta["accent"],
			"cost_vp": cost,
			"owned": unlocked,
			"equipped": false,
			"can_equip": false,
			"can_buy": (not unlocked) and bool(li.get("can_buy", false)),
			"lock_hint": String(li.get("hint", "")),
			"lock_badge": String(li.get("badge", "")),
		})

	# 3. Aksesori 3D Cup Racing (RacingCatalog.ACCESSORIES)
	for aid in RacingCatalog.ACC_ORDER:
		var acc_id: String = String(aid)
		if acc_id == "acc_none":
			continue
		var adef: Dictionary = RacingCatalog.ACCESSORIES.get(acc_id, {})
		var li: Dictionary = RacingCatalog.get_lock_info("acc", acc_id)
		var avis: Dictionary = ACC_VISUAL.get(acc_id, {"icon": "⚙️", "color": NEON, "accent": GOLD})
		var unlocked: bool = bool(li.get("unlocked", false))
		var cost: int = maxi(0, int(li.get("cost_vp", 0)))
		out.append({
			"id": "rc_acc_" + acc_id,
			"buy_id": String(li.get("buy_id", "rc_acc_" + acc_id)),
			"kind": "racing_acc",
			"slot": "",
			"cat": "racing_gear",
			"modes": ["racing"],
			"mode_badge": "RACING ONLY",
			"mode_col": EMERALD,
			"title": String(adef.get("name", acc_id)),
			"subtitle": String(adef.get("desc", "Aksesori 3D Cup Racing")),
			"icon": String(avis["icon"]),
			"color": avis["color"],
			"accent": avis["accent"],
			"cost_vp": cost,
			"owned": unlocked,
			"equipped": false,
			"can_equip": false,
			"can_buy": (not unlocked) and bool(li.get("can_buy", false)),
			"lock_hint": String(li.get("hint", "")),
			"lock_badge": String(li.get("badge", "")),
		})

	# 4. Paket DLC (Map Arena, Sirkuit Racing, Stadion Cup Ball, Cosmetic)
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_var in pkgs:
			if not (p_var is Dictionary):
				continue
			var pkg: Dictionary = p_var as Dictionary
			var pid: String = String(pkg.get("id", "")).strip_edges()
			if pid == "":
				continue
			var pkind: String = String(pkg.get("kind", "map")).strip_edges().to_lower()
			var li: Dictionary = dlc.call("get_lock_info", pid) as Dictionary if dlc.has_method("get_lock_info") else {"unlocked": true, "cost_vp": 0, "can_buy": false}
			var unlocked: bool = bool(li.get("unlocked", true))
			var cost: int = maxi(0, int(li.get("cost_vp", int(pkg.get("cost_vp", 0)))))
			var p_modes: Array = ["br", "tdm", "other"]
			var p_badge: String = "ARENA / BR"
			var p_col: Color = NEON
			var p_ico: String = "🗺️"
			if pkind == "bgm":
				continue
			if pkind == "track":
				p_modes = ["racing"]
				p_badge = "RACING ONLY"
				p_col = EMERALD
				p_ico = "🏁"
			elif pkind == "stadium":
				p_modes = ["cupball"]
				p_badge = "BALL ONLY"
				p_col = Color(0.32, 0.72, 1.0)
				p_ico = "🏟️"
			elif pkind == "ludo":
				p_modes = ["other"]
				p_badge = "LUDO ONLY"
				p_col = Color(0.24, 0.88, 1.0)
				p_ico = "🎲"
			elif pkind == "dice":
				p_modes = ["other"]
				p_badge = "LUDO DICE"
				p_col = Color(1.0, 0.78, 0.18)
				p_ico = "🎲"
			elif pkind == "flag":
				p_modes = ["other"]
				p_badge = "LUDO FLAG"
				p_col = Color(0.98, 0.44, 0.24)
				p_ico = "🚩"
			elif pkind != "map":
				p_modes = ["other"]
				p_badge = "DLC"
				p_col = MAGENTA
				p_ico = "📦"
			out.append({
				"id": "dlc_" + pid,
				"buy_id": "dlc_" + pid,
				"kind": "dlc",
				"slot": "",
				"cat": "dlc",
				"modes": p_modes,
				"mode_badge": p_badge,
				"mode_col": p_col,
				"title": String(pkg.get("title", pid.capitalize())),
				"subtitle": String(pkg.get("description", "Paket konten DLC eksklusif.")),
				"icon": p_ico,
				"color": p_col,
				"accent": GOLD,
				"cost_vp": cost,
				"owned": unlocked,
				"equipped": false,
				"can_equip": false,
				"can_buy": (not unlocked) and bool(li.get("can_buy", false)),
				"lock_hint": String(li.get("hint", "")),
				"lock_badge": String(li.get("badge", "")),
			})

	# Katalog Musik / DLC BGM (bawaan The Cup Tip + seluruh DLC BGM Ludo)
	var sfx_cat: Node = _find_sfx()
	if sfx_cat != null and sfx_cat.has_method("list_available_bgms"):
		var cur_bgm: String = String(sfx_cat.get("active_bgm_id")) if "active_bgm_id" in sfx_cat else "default"
		var bgm_list: Array = sfx_cat.call("list_available_bgms") as Array
		for bi_v in bgm_list:
			if not (bi_v is Dictionary):
				continue
			var bi: Dictionary = bi_v as Dictionary
			var bid: String = String(bi.get("id", "")).strip_edges().to_lower()
			if bid == "":
				continue
			var is_builtin_b: bool = bool(bi.get("builtin", false))
			var binst: bool = bool(bi.get("installed", is_builtin_b))
			var bli: Dictionary = bi.get("lock", {}) as Dictionary
			var bunl: bool = true if is_builtin_b else bool(bli.get("unlocked", true))
			var bcost: int = 0 if is_builtin_b else maxi(0, int(bli.get("cost_vp", 0)))
			var in_pl: bool = bool(sfx_cat.call("is_in_playlist", bid)) if sfx_cat.has_method("is_in_playlist") else false
			var bbadge: String = "BAWAAN" if is_builtin_b else ("TERUNDUH" if binst else "★ DLC MUSIK")
			if in_pl:
				bbadge += " · PL"
			out.append({
				"id": "bgm_" + bid,
				"raw_bgm_id": bid,
				"buy_id": "dlc_" + bid,
				"kind": "bgm",
				"slot": "bgm",
				"cat": "bgm",
				"modes": ["br", "tdm", "racing", "cupball", "other"],
				"mode_badge": bbadge,
				"mode_col": Color(0.46, 0.58, 1.0) if not is_builtin_b else EMERALD,
				"title": String(bi.get("title", bid)),
				"subtitle": String(bi.get("description", "Musik latar DLC yang bisa diputar di Lobi & Match.")),
				"icon": "🎵",
				"color": Color(0.42, 0.54, 1.0),
				"accent": NEON,
				"cost_vp": bcost,
				"owned": bunl,
				"equipped": (cur_bgm == bid),
				"installed": binst,
				"in_playlist": in_pl,
				"can_equip": true,
				"can_buy": (not bunl) and bool(bli.get("can_buy", false)),
				"lock_hint": String(bli.get("hint", "")),
				"lock_badge": String(bli.get("badge", "")),
			})
	return out

func _find_sfx() -> Node:
	var n: Node = get_node_or_null("/root/Sfx")
	if n != null:
		return n
	if get_tree() != null and get_tree().root != null:
		return get_tree().root.find_child("Sfx", true, false)
	return null

func _on_bgm_track_changed(_tid: String, _title: String) -> void:
	_redraw_all()

func _refresh_bgm_bar() -> void:
	if _bgm_bar == null:
		return
	var is_bgm: bool = (_active_cat == "bgm")
	_bgm_bar.visible = is_bgm
	if not is_bgm:
		return
	var sfx_b: Node = _find_sfx()
	var mode_s: String = String(sfx_b.call("get_bgm_mode")) if (sfx_b != null and sfx_b.has_method("get_bgm_mode")) else "map"
	var pl_arr: Array = (sfx_b.call("get_bgm_playlist") as Array) if (sfx_b != null and sfx_b.has_method("get_bgm_playlist")) else []
	var now_t: String = String(sfx_b.call("get_active_bgm_title")) if (sfx_b != null and sfx_b.has_method("get_active_bgm_title")) else "Bawaan"
	if _bgm_mode_btn != null:
		_bgm_mode_btn.text = ("PLAYLIST (%d)" % pl_arr.size()) if mode_s == "playlist" else "MODE: BAWAAN"
		_bgm_mode_btn.queue_redraw()
	if _bgm_next_btn != null:
		_bgm_next_btn.visible = (mode_s == "playlist" and pl_arr.size() > 1)
	if _bgm_now_lbl != null:
		_bgm_now_lbl.text = "♪ %s" % now_t

func _filter_items(all_items: Array) -> Array:
	var out: Array = []
	for it in all_items:
		var m_ok: bool = (_active_mode == "all") or (it["modes"] as Array).has(_active_mode)
		var c_ok: bool = (_active_cat == "all") or (String(it["cat"]) == _active_cat)
		if m_ok and c_ok:
			out.append(it)
	return out

func _trigger_item_action(it: Dictionary) -> void:
	var rcn: Node = get_node_or_null("/root/RankingClient")
	if rcn == null:
		return
	var owned: bool = bool(it["owned"])
	var can_equip: bool = bool(it["can_equip"])
	var title_s: String = String(it["title"])
	if owned:
		if String(it.get("kind", "")) == "bgm":
			var sfx_eq: Node = _find_sfx()
			var raw_b: String = String(it.get("raw_bgm_id", ""))
			if sfx_eq != null and sfx_eq.has_method("set_active_bgm") and raw_b != "":
				var ok_b: bool = bool(sfx_eq.call("set_active_bgm", raw_b))
				if ok_b:
					_set_status("♪ %s diputar! Musik latar diperbarui." % title_s, EMERALD)
				else:
					_set_status("⬇ Mengunduh %s... Akan diputar otomatis begitu selesai." % title_s, NEON)
				_redraw_all()
			return
		if can_equip:
			var slot_s: String = String(it["slot"])
			var iid: String = String(it["id"])
			if rcn.has_method("equip_cosmetic") and rcn.equip_cosmetic(slot_s, iid):
				_set_status("%s berhasil dipasang ke Buddy!" % title_s, EMERALD)
		else:
			_set_status("%s sudah terbuka — pilih langsung di lobi mode!" % title_s, EMERALD)
		return
	if not bool(it["can_buy"]):
		var hint: String = String(it.get("lock_hint", ""))
		_set_status(hint if hint != "" else "Selesaikan syarat untuk membuka item ini.", GOLD)
		return
	var buy_id: String = String(it["buy_id"])
	_busy_item = buy_id
	_set_status("Memproses pembelian %s..." % title_s, GOLD)
	_redraw_all()
	if rcn.has_method("buy_cosmetic"):
		rcn.buy_cosmetic(buy_id)

func _redraw_all() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	var vp_val: int = int(rc.vp_total) if (rc != null and "vp_total" in rc) else 0
	var ld: Dictionary = rc.get_equipped_cosmetics() if (rc != null and rc.has_method("get_equipped_cosmetics")) else BuddyCosmetics.DEFAULT_LOADOUT.duplicate(true)
	var srv_cat: Array = rc.shop_catalog if (rc != null and "shop_catalog" in rc) else []

	if _vp_pill != null:
		_vp_pill.set_vp(vp_val)

	for m_key in _mode_btns.keys():
		var mb: ModeSidebarBtn = _mode_btns[m_key] as ModeSidebarBtn
		if mb != null:
			mb.set_active(String(m_key) == _active_mode)

	for c_key in _tab_btns.keys():
		var tb: HexTabBtn = _tab_btns[c_key] as HexTabBtn
		if tb != null:
			tb.set_active(String(c_key) == _active_cat)

	var all_items: Array = _collect_all_items(rc, ld, srv_cat)
	var filtered: Array = _filter_items(all_items)

	var total_pages: int = maxi(1, int(ceil(float(filtered.size()) / float(PAGE_SIZE))))
	_page_idx = clampi(_page_idx, 0, total_pages - 1)

	if _page_lbl != null:
		_page_lbl.text = "%d / %d" % [_page_idx + 1, total_pages]
	if _page_prev_btn != null:
		_page_prev_btn.disabled = (_page_idx <= 0)
	if _page_next_btn != null:
		_page_next_btn.disabled = (_page_idx >= total_pages - 1)

	# Pastikan _selected_id menunjuk item valid pada filter saat ini
	var selected_item: Dictionary = {}
	for it in filtered:
		if String(it["id"]) == _selected_id:
			selected_item = it
			break
	if selected_item.is_empty() and not filtered.is_empty():
		var first_idx: int = mini(_page_idx * PAGE_SIZE, filtered.size() - 1)
		selected_item = filtered[first_idx]
		_selected_id = String(selected_item["id"])

	# Render Grid 3x2 halaman aktif
	if _grid_box != null:
		for ch in _grid_box.get_children():
			ch.queue_free()

		if filtered.is_empty():
			var empty_l := UiTheme.label("Belum ada item untuk kombinasi mode & kategori ini.", 14, Color(0.70, 0.84, 0.98), 3)
			empty_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_grid_box.add_child(empty_l)
		else:
			var start_i: int = _page_idx * PAGE_SIZE
			var end_i: int = mini(filtered.size(), start_i + PAGE_SIZE)
			for i in range(start_i, end_i):
				var it: Dictionary = filtered[i]
				var iid: String = String(it["id"])
				var buy_id: String = String(it["buy_id"])
				var cost: int = int(it["cost_vp"])
				var owned: bool = bool(it["owned"])
				var equipped: bool = bool(it["equipped"])
				var can_buy: bool = bool(it["can_buy"]) and vp_val >= cost
				var is_sel: bool = (iid == _selected_id)

				var b_col: Color = EMERALD if equipped else (NEON if owned else (GOLD if can_buy else Color(0.28, 0.44, 0.68)))
				var card := ShopGridCard.new(b_col, is_sel, equipped or can_buy)
				var cap_sel_id: String = iid
				card.gui_input.connect(func(ev: InputEvent):
					var mb_ev := ev as InputEventMouseButton
					if mb_ev != null and mb_ev.pressed and mb_ev.button_index == MOUSE_BUTTON_LEFT:
						_selected_id = cap_sel_id
						_redraw_all()
				)
				_grid_box.add_child(card)

				var cvb := VBoxContainer.new()
				cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				cvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
				cvb.alignment = BoxContainer.ALIGNMENT_CENTER
				cvb.add_theme_constant_override("separation", 4)
				cvb.mouse_filter = Control.MOUSE_FILTER_PASS
				card.add_child(cvb)

				# Baris atas kartu: Badge Mode
				var top_r := HBoxContainer.new()
				top_r.alignment = BoxContainer.ALIGNMENT_BEGIN
				top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cvb.add_child(top_r)
				var m_col: Color = it["mode_col"]
				var tag_pill := UiTheme.pill(String(it["mode_badge"]), Color(m_col.r * 0.25, m_col.g * 0.25, m_col.b * 0.30, 0.92), m_col.lightened(0.32))
				tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				top_r.add_child(tag_pill)

				# Nama Item
				var name_l := UiTheme.label(String(it["title"]), 13, Color(0.98, 0.99, 1.0), 3)
				name_l.clip_text = true
				name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cvb.add_child(name_l)

				# Swatch Heksagon di tengah
				var sw_cc := CenterContainer.new()
				sw_cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
				sw_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cvb.add_child(sw_cc)
				var sw := HexSwatchBadge.new(it["color"], it["accent"], String(it["icon"]))
				sw.custom_minimum_size = Vector2(56, 56)
				sw_cc.add_child(sw)

				# Harga / Status
				var pr_txt: String = ""
				var pr_col: Color = GOLD
				if equipped:
					pr_txt = "★ DIPAKAI"
					pr_col = EMERALD
				elif owned:
					pr_txt = "DIMILIKI" if cost > 0 else "GRATIS"
					pr_col = EMERALD
				elif bool(it["can_buy"]):
					pr_txt = "★ %d VP" % cost
					pr_col = GOLD if vp_val >= cost else Color(0.76, 0.84, 0.96)
				else:
					pr_txt = String(it["lock_badge"]) if String(it["lock_badge"]) != "" else "TERKUNCI"
					pr_col = Color(0.86, 0.72, 1.0)
				var pr_l := UiTheme.label(pr_txt, 12, pr_col, 2)
				pr_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cvb.add_child(pr_l)

				# Tombol aksi cepat kartu
				var btn_txt: String = "BELI"
				var btn_col: Color = GOLD
				var btn_dis: bool = false
				var btn_muted: bool = false
				if equipped:
					btn_txt = "DIPUTAR" if String(it.get("kind", "")) == "bgm" else "DIPAKAI"
					btn_col = EMERALD
					btn_dis = true
					btn_muted = true
				elif owned:
					if String(it.get("kind", "")) == "bgm":
						btn_txt = "PUTAR" if bool(it.get("installed", true)) else "UNDUH"
						btn_col = NEON if bool(it.get("installed", true)) else GOLD
						btn_dis = false
						btn_muted = false
					else:
						btn_txt = "PASANG" if bool(it["can_equip"]) else "TERBUKA"
						btn_col = NEON if bool(it["can_equip"]) else EMERALD
						btn_dis = not bool(it["can_equip"])
						btn_muted = not bool(it["can_equip"])
				elif _busy_item == buy_id:
					btn_txt = "PROSES..."
					btn_col = GOLD
					btn_dis = true
					btn_muted = true
				elif bool(it["can_buy"]):
					btn_txt = "BELI"
					btn_col = GOLD if vp_val >= cost else Color(0.28, 0.44, 0.68)
					btn_dis = vp_val < cost
					btn_muted = vp_val < cost
				else:
					btn_txt = "SYARAT"
					btn_col = Color(0.32, 0.38, 0.56)
					btn_dis = false
					btn_muted = true

				var card_btn := CyberActionBtn.new(btn_txt, btn_col, "", Vector2(0, 32), 12, btn_muted)
				card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				card_btn.disabled = btn_dis
				var cap_it: Dictionary = it
				card_btn.pressed.connect(func():
					_selected_id = String(cap_it["id"])
					_trigger_item_action(cap_it)
				)
				cvb.add_child(card_btn)

	# Render Panel PREVIEW ITEM (Kanan)
	_refresh_bgm_bar()
	_render_preview_panel(selected_item, ld, vp_val)

func _render_preview_panel(it: Dictionary, ld: Dictionary, vp_val: int) -> void:
	if _preview_cta_wrap != null:
		for ch in _preview_cta_wrap.get_children():
			ch.queue_free()

	if it.is_empty():
		if _preview != null:
			_preview.visible = true
			if _preview.has_method("set_loadout"):
				_preview.set_loadout(ld)
		if _preview_badge_wrap != null:
			_preview_badge_wrap.visible = false
		if _preview_mode_l != null:
			_preview_mode_l.text = "VICTORY SHOP"
		if _preview_title_l != null:
			_preview_title_l.text = "Tidak ada item"
		if _preview_desc_l != null:
			_preview_desc_l.text = "Ganti filter mode game atau kategori item di sebelah kiri."
		if _preview_price_l != null:
			_preview_price_l.text = ""
		return

	var is_buddy: bool = (String(it["kind"]) == "buddy")
	if _preview != null:
		_preview.visible = is_buddy
		if is_buddy and _preview.has_method("set_loadout"):
			# Live try-on: tampilkan item yang dipilih langsung pada Buddy!
			var try_ld: Dictionary = ld.duplicate(true)
			try_ld[String(it["slot"])] = String(it["id"])
			_preview.set_loadout(try_ld)

	if _preview_badge_wrap != null:
		_preview_badge_wrap.visible = not is_buddy
		if not is_buddy:
			for ch in _preview_badge_wrap.get_children():
				ch.queue_free()
			var big_sw := HexSwatchBadge.new(it["color"], it["accent"], String(it["icon"]))
			big_sw.custom_minimum_size = Vector2(120, 120)
			_preview_badge_wrap.add_child(big_sw)

	if _preview_mode_l != null:
		_preview_mode_l.text = "%s · %s" % [String(it["mode_badge"]), String(it["cat"]).to_upper().replace("_", " ")]
		var mc: Color = it["mode_col"]
		_preview_mode_l.add_theme_color_override("font_color", mc.lightened(0.28))

	if _preview_title_l != null:
		_preview_title_l.text = String(it["title"])

	if _preview_desc_l != null:
		var d_txt: String = String(it["subtitle"])
		if not bool(it["owned"]) and String(it["lock_hint"]) != "":
			d_txt += "\n" + String(it["lock_hint"])
		_preview_desc_l.text = d_txt

	var cost: int = int(it["cost_vp"])
	var owned: bool = bool(it["owned"])
	var equipped: bool = bool(it["equipped"])
	var buy_id: String = String(it["buy_id"])

	if _preview_price_l != null:
		if equipped:
			_preview_price_l.text = "✓ SEDANG DIPAKAI"
			_preview_price_l.add_theme_color_override("font_color", EMERALD)
		elif owned:
			_preview_price_l.text = "✓ SUDAH DIMILIKI"
			_preview_price_l.add_theme_color_override("font_color", EMERALD)
		elif bool(it["can_buy"]):
			_preview_price_l.text = "HARGA: ★ %d VP" % cost
			_preview_price_l.add_theme_color_override("font_color", GOLD if vp_val >= cost else Color(1.0, 0.56, 0.46))
		else:
			_preview_price_l.text = String(it["lock_badge"]) if String(it["lock_badge"]) != "" else "TERKUNCI"
			_preview_price_l.add_theme_color_override("font_color", Color(0.86, 0.72, 1.0))

	if _preview_cta_wrap != null:
		var cta_txt: String = "BELI SEKARANG"
		var cta_col: Color = GOLD
		var cta_ico: String = "trophy"
		var cta_dis: bool = false
		var cta_muted: bool = false
		if equipped:
			cta_txt = "SEDANG DIPUTAR" if String(it.get("kind", "")) == "bgm" else "SEDANG DIPAKAI"
			cta_col = EMERALD
			cta_ico = "check"
			cta_dis = true
			cta_muted = true
		elif owned:
			if String(it.get("kind", "")) == "bgm":
				var is_inst_b: bool = bool(it.get("installed", true))
				cta_txt = "▶ PUTAR SEKARANG" if is_inst_b else "⬇ UNDUH & PUTAR"
				cta_col = NEON if is_inst_b else GOLD
				cta_ico = "check" if is_inst_b else ""
			elif bool(it["can_equip"]):
				cta_txt = "PASANG SEKARANG"
				cta_col = NEON
				cta_ico = "check"
			else:
				cta_txt = "SUDAH TERBUKA"
				cta_col = EMERALD
				cta_ico = "check"
				cta_dis = true
				cta_muted = true
		elif _busy_item == buy_id:
			cta_txt = "MEMPROSES..."
			cta_col = GOLD
			cta_ico = ""
			cta_dis = true
			cta_muted = true
		elif bool(it["can_buy"]):
			if vp_val >= cost:
				cta_txt = "BELI SEKARANG"
				cta_col = GOLD
				cta_ico = "trophy"
			else:
				cta_txt = "VP KURANG (%d)" % cost
				cta_col = Color(0.28, 0.44, 0.68)
				cta_ico = "lock"
				cta_dis = true
				cta_muted = true
		else:
			cta_txt = "LIHAT SYARAT"
			cta_col = Color(0.32, 0.38, 0.56)
			cta_ico = "lock"
			cta_muted = true

		var cta_b := CyberActionBtn.new(cta_txt, cta_col, cta_ico, Vector2(0, 44), 14, cta_muted)
		cta_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cta_b.disabled = cta_dis
		var cap_it: Dictionary = it
		cta_b.pressed.connect(func(): _trigger_item_action(cap_it))
		_preview_cta_wrap.add_child(cta_b)

		if String(it.get("kind", "")) == "bgm" and owned:
			var in_pl_p: bool = bool(it.get("in_playlist", false))
			var pl_txt: String = "✓ DI PLAYLIST (HAPUS)" if in_pl_p else "+ TAMBAH KE PLAYLIST"
			var pl_col: Color = EMERALD if in_pl_p else Color(0.46, 0.58, 1.0)
			var pl_b := CyberActionBtn.new(pl_txt, pl_col, "", Vector2(0, 36), 12, false)
			pl_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cap_bid: String = String(it.get("raw_bgm_id", ""))
			var cap_ttl: String = String(it.get("title", "Musik"))
			pl_b.pressed.connect(func():
				var sfx_pl: Node = _find_sfx()
				if sfx_pl != null and sfx_pl.has_method("toggle_playlist_track") and cap_bid != "":
					var added_pl: bool = bool(sfx_pl.call("toggle_playlist_track", cap_bid))
					_set_status(("%s ditambahkan ke Playlist!" % cap_ttl) if added_pl else ("%s dihapus dari Playlist." % cap_ttl), EMERALD if added_pl else GOLD)
					_redraw_all()
			)
			_preview_cta_wrap.add_child(pl_b)
