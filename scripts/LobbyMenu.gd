extends VBoxContainer
# LobbyMenu.gd — Main Menu bergaya Cyberpunk Esports (4-card visible carousel, chamfered neon frames,
# logo THE CUP TIP bersayap emas + mahkota, profil avatar kiri, dock bawah futuristik) + Router 15 Mode + 8 Bahasa.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ModeRegistry = preload("res://scripts/ModeRegistry.gd")
const Loc = preload("res://scripts/Loc.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const PlayerWallet = preload("res://scripts/PlayerWallet.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const ProfilePageScript = preload("res://scripts/ProfilePage.gd")
const RankingPanelScript = preload("res://scripts/RankingPanel.gd")
const MissionsPageScript = preload("res://scripts/MissionsPage.gd")
const SeasonProgressPageScript = preload("res://scripts/SeasonProgressPage.gd")
const WorkshopPageScript = preload("res://scripts/WorkshopPage.gd")
const SponsorAdModalScript = preload("res://scripts/SponsorAdModal.gd")

const NEON: Color = Color(0.18, 0.88, 1.0)
const CARD_W: float = 310.0   # kartu lebar & datar (poster 2:3 hanya terpotong ~7%)
const CARD_H: float = 408.0
const CARD_PAD: float = 14.0  # ruang glow di sekeliling kartu (dalam SubViewport)
const CARD_GAP: float = 6.0
# Kartu DATAR: tanpa kemiringan / perspektif. Shader di bawah dipertahankan sebagai pemetaan identitas (tilt = 0).
const TILT_SEL: float = 0.0
const TILT_SIDE: float = 0.0

# Kartu dirender ke SubViewport lalu ditampilkan lewat shader ini. Dengan tilt = 0 hasilnya persis datar (tanpa trapesium).
const TILT_SHADER: String = """
shader_type canvas_item;
uniform float tilt = 0.3;
uniform float persp = 0.45;
uniform float dim = 1.0;
void fragment() {
	float s = sin(tilt);
	float c = cos(tilt);
	float fit = 1.0 - s * persp;
	vec2 o = (UV * 2.0 - 1.0) / fit;
	float den = c + o.y * s * persp;
	if (den <= 0.02) {
		discard;
	}
	float sy = o.y / den;
	float sc = 1.0 / (1.0 - sy * s * persp);
	float sx = o.x / sc;
	vec2 src = vec2(sx, sy) * 0.5 + 0.5;
	float m = min(min(src.x, 1.0 - src.x), min(src.y, 1.0 - src.y));
	float mask = smoothstep(0.0, 0.01, m);
	vec4 t = texture(TEXTURE, clamp(src, vec2(0.0), vec2(1.0)));
	COLOR = vec4(t.rgb * dim, t.a * mask);
}
"""

# data bacaan HUD per mode: [label, nilai, isi_bar (-1 = tanpa bar)]
const HUD_ROWS: Dictionary = {
	"tdm": [["FORMAT", "4v4v4v4", -1.0], ["PEMAIN", "16", -1.0], ["AKSI", "TINGGI", 0.85], ["STRATEGI", "SEDANG", 0.55]],
	"bomb": [["FORMAT", "4 TIM", -1.0], ["TIMER BOM", "15 DTK", -1.0], ["AKSI", "TINGGI", 0.8], ["STRATEGI", "TINGGI", 0.85]],
	"flags": [["FORMAT", "4v4v4v4", -1.0], ["TUJUAN", "RAMPAS BENDERA", -1.0], ["AKSI", "SEDANG", 0.65], ["STRATEGI", "TINGGI", 0.8]],
	"kill": [["FORMAT", "4v4v4v4", -1.0], ["RESPAWN", "3 DTK", -1.0], ["AKSI", "MAKSIMAL", 1.0], ["STRATEGI", "RENDAH", 0.35]],
	"br": [["PEMAIN", "16-100", -1.0], ["ZONA", "BADAI 3D", -1.0], ["AKSI", "TINGGI", 0.8], ["STRATEGI", "TINGGI", 0.9]],
	"racing": [["PEMBALAP", "6", -1.0], ["FITUR", "DRIFT + ITEM", -1.0], ["AKSI", "MAKSIMAL", 0.95], ["STRATEGI", "SEDANG", 0.5]],
	"survival": [["FORMAT", "CO-OP 4 SKUAD", -1.0], ["BOSS", "TIAP 3 WAVE", -1.0], ["AKSI", "TINGGI", 0.85], ["STRATEGI", "SEDANG", 0.6]],
	"cupball": [["FORMAT", "5v5", -1.0], ["DURASI", "2 MENIT", -1.0], ["AKSI", "TINGGI", 0.8], ["STRATEGI", "SEDANG", 0.55]],
	"ludo": [["FORMAT", "2-4 PEMAIN", -1.0], ["PAPAN", "3D DLC JSON", -1.0], ["AKSI", "SANTAI", 0.55], ["STRATEGI", "TINGGI", 0.9]],
}

signal colors_changed(player_idx: int, enemy_idx: int)
signal start_requested(map_key: String, difficulty: String, player_idx: int, enemy_idx: int)
signal mode_options(mode_id: String, options: Dictionary)

var _state: Dictionary = {
	"map": MapLoader.DEFAULT_ID,
	"diff": "normal",
	"pc": 0,
	"ec": 1,
}
var _mode_id: String = "tdm"
var _home: Control
var _profile_page: Control = null
var _ranking_overlay: Control = null
var _missions_overlay: Control = null
var _season_overlay: Control = null
var _workshop_overlay: Control = null
var _hint: Label
var _home_color_label: Label
var _lobby_mission_btn: Control = null
var _avatar_tex: TextureRect = null
var _avatar_ring: PanelContainer = null
var _lang_btn: Button = null
var _modes_pill: Label = null
var _sec_lbl: Label = null
var _carousel_scroll: ScrollContainer
var _btn_prev: CyberArrowBtn
var _btn_next: CyberArrowBtn
var _mode_cards: Array = []
var _mode_dots: Array = []
var _hud_cells: Array = []
var _hud_title: Label = null
var _tilt_tween: Tween = null
var _selected_mode_idx: int = 0
var _scroll_tween: Tween = null
var _settings_layer: Control = null
var _off_pill: Label = null
var _prof_name_l: Label = null
var _prof_lv_l: Label = null
var _prof_rank_l: Label = null
var _prof_xp_fill: ColorRect = null
var _rp_lbl: Label = null
var _lobbies: Dictionary = {}
var _coin_lbl: Label = null            # label saldo koin di bar profil (diperbarui saat hadiah Sponsor Card diklaim)
var _sponsor_modal = null              # modal Sponsor Card (SponsorAdModal.gd), dibuat saat pertama dibuka


# ---------------------------------------------------------------- Tombol pengaturan heksagon (roda gigi)
class GearButton extends Control:
	signal pressed
	var _down: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_down = (ev as InputEventMouseButton).pressed
			if not _down:
				pressed.emit()
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var R: float = minf(size.x, size.y) * 0.5 - 3.0
		var hex := PackedVector2Array()
		for i in range(6):
			var a: float = deg_to_rad(60.0 * float(i) + 30.0)
			hex.append(c + Vector2(cos(a), sin(a)) * R)
		draw_colored_polygon(hex, Color(0.05, 0.13, 0.30, 0.95) if not _down else Color(0.10, 0.24, 0.50, 0.98))
		var loop := hex.duplicate()
		loop.append(hex[0])
		draw_polyline(loop, Color(0.30, 0.90, 1.0, 0.95), 3.0, true)
		# roda gigi
		var teeth: int = 8
		for i in range(teeth):
			var a2: float = TAU * float(i) / float(teeth)
			var d := Vector2(cos(a2), sin(a2))
			draw_line(c + d * (R * 0.50), c + d * (R * 0.66), Color(1, 1, 1), 5.0, true)
		draw_arc(c, R * 0.46, 0.0, TAU, 28, Color(1, 1, 1), 5.0, true)
		draw_circle(c, R * 0.18, Color(0.05, 0.13, 0.30))

# ---------------------------------------------------------------- Tombol ikon heksagon piala/ranking (selaras GearButton)
# Tombol navigasi futuristik bersudut miring (chamfered HUD) untuk MISI · RANK · SHOP di samping profil
class CyberNavBtn extends Control:
	signal pressed
	var icon_kind: String = "misi"
	var label_text: String = "MISI"
	var accent: Color = Color(0.18, 0.88, 1.0)
	var badge_count: int = 0
	var _down: bool = false
	var _hover: bool = false

	func _init(kind: String, lbl: String, col: Color) -> void:
		icon_kind = kind
		label_text = lbl
		accent = col
		custom_minimum_size = Vector2(72, 62)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; _down = false; queue_redraw())

	func set_badge(n: int) -> void:
		badge_count = maxi(0, n)
		queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			_down = mb.pressed
			if not _down and Rect2(Vector2.ZERO, size).has_point(mb.position):
				pressed.emit()
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var cut: float = 10.0
		var pad: float = 2.0
		# Poligon futuristik chamfer (potong sudut kiri-atas & kanan-bawah)
		var poly := PackedVector2Array([
			Vector2(pad + cut, pad),
			Vector2(w - pad, pad),
			Vector2(w - pad, h - pad - cut),
			Vector2(w - pad - cut, h - pad),
			Vector2(pad, h - pad),
			Vector2(pad, pad + cut),
		])
		var bg_col: Color = Color(0.03, 0.08, 0.20, 0.92)
		if _down:
			bg_col = Color(0.09, 0.20, 0.40, 0.98)
		elif _hover:
			bg_col = Color(0.06, 0.14, 0.30, 0.96)
		draw_colored_polygon(poly, bg_col)

		# Kilau kaca cyber miring di sisi atas
		var sheen := PackedVector2Array([
			Vector2(pad + cut, pad),
			Vector2(w - pad, pad),
			Vector2(w - pad, h * 0.44),
			Vector2(pad, h * 0.30),
			Vector2(pad, pad + cut),
		])
		draw_colored_polygon(sheen, Color(accent.r, accent.g, accent.b, 0.12 if not _hover else 0.20))

		# Strip neon menyala di tepi atas
		draw_line(Vector2(pad + cut + 4.0, pad + 2.5), Vector2(w - pad - 6.0, pad + 2.5), accent, 3.0, true)

		# Outline neon + glow luar
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.32), 5.0, true)
		draw_polyline(loop, accent.lightened(0.18) if (_hover or _down) else accent, 2.2, true)

		# Ikon vektor futuristik di bagian atas
		var ic := Vector2(w * 0.5, h * 0.38)
		var ic_col: Color = accent.lightened(0.32)
		if icon_kind == "misi":
			# Target misi + centang energi
			draw_arc(ic, 9.5, 0.0, TAU, 24, ic_col, 2.2, true)
			draw_line(ic + Vector2(-12.5, 0), ic + Vector2(-6.5, 0), ic_col, 2.0, true)
			draw_line(ic + Vector2(6.5, 0), ic + Vector2(12.5, 0), ic_col, 2.0, true)
			draw_line(ic + Vector2(0, -12.5), ic + Vector2(0, -6.5), ic_col, 2.0, true)
			draw_line(ic + Vector2(0, 6.5), ic + Vector2(0, 12.5), ic_col, 2.0, true)
			draw_circle(ic, 3.0, Color(1, 1, 1))
		elif icon_kind == "rank":
			# Mahkota / chevron pangkat futuristik
			var crown := PackedVector2Array([
				ic + Vector2(-10.5, 6.5),
				ic + Vector2(-11.5, -5.5),
				ic + Vector2(-4.5, 0.5),
				ic + Vector2(0.0, -8.5),
				ic + Vector2(4.5, 0.5),
				ic + Vector2(11.5, -5.5),
				ic + Vector2(10.5, 6.5),
			])
			draw_colored_polygon(crown, ic_col)
			draw_line(ic + Vector2(-10.5, 9.5), ic + Vector2(10.5, 9.5), Color(1, 1, 1, 0.9), 2.2, true)
		else:
			# Berlian / tas toko futuristik (SHOP)
			var gem := PackedVector2Array([
				ic + Vector2(-8.0, -7.5),
				ic + Vector2(8.0, -7.5),
				ic + Vector2(12.0, -1.5),
				ic + Vector2(0.0, 10.5),
				ic + Vector2(-12.0, -1.5),
			])
			draw_colored_polygon(gem, Color(accent.r, accent.g, accent.b, 0.35))
			var gloop := gem.duplicate(); gloop.append(gem[0])
			draw_polyline(gloop, ic_col, 2.2, true)
			draw_line(ic + Vector2(-11.5, -1.5), ic + Vector2(11.5, -1.5), Color(1, 1, 1, 0.85), 1.6, true)

		# Label tajam di bawah ikon
		var font := ThemeDB.fallback_font
		var txt_y: float = h - 9.0
		draw_string(font, Vector2(0, txt_y + 1.2), label_text, HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(0.02, 0.04, 0.10, 0.95))
		draw_string(font, Vector2(0, txt_y), label_text, HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(0.96, 0.99, 1.0))

		# Lencana notifikasi jumlah misi siap klaim
		if badge_count > 0:
			var bc := Vector2(w - 11.0, 11.0)
			draw_circle(bc, 9.5, Color(0.96, 0.22, 0.26))
			draw_arc(bc, 9.5, 0.0, TAU, 18, Color(1.0, 0.90, 0.30), 1.8, true)
			draw_string(font, Vector2(bc.x - 9.0, bc.y + 4.0), str(badge_count), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 11, Color(1, 1, 1))


# Tombol panah carousel futuristik bergaya sayap holografik + double-chevron bercahaya
class CyberArrowBtn extends Control:
	signal pressed
	var dir: int = -1   # -1 = kiri, +1 = kanan
	var accent: Color = Color(0.18, 0.88, 1.0)
	var _enabled: bool = true
	var _down: bool = false
	var _hover: bool = false
	var _t: float = 0.0
	var _hover_t: float = 0.0
	var _press_t: float = 0.0

	func _init(d: int, col: Color = Color(0.18, 0.88, 1.0)) -> void:
		dir = -1 if d < 0 else 1
		accent = col
		custom_minimum_size = Vector2(54, 114)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _hover = true)
		mouse_exited.connect(func(): _hover = false; _down = false)

	func set_active(v: bool) -> void:
		_enabled = v
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
		if not v:
			_hover = false
			_down = false
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		var target_h: float = 1.0 if (_hover and _enabled) else 0.0
		var target_p: float = 1.0 if (_down and _enabled) else 0.0
		_hover_t = lerpf(_hover_t, target_h, minf(1.0, delta * 14.0))
		_press_t = lerpf(_press_t, target_p, minf(1.0, delta * 22.0))
		queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if not _enabled:
			return
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			_down = mb.pressed
			if not _down and Rect2(Vector2.ZERO, size).has_point(mb.position):
				pressed.emit()
			queue_redraw()

	func _draw_chevron(tip: Vector2, arm_w: float, arm_h: float, thickness: float, col: Color, glow_col: Color) -> void:
		var d: float = float(dir)
		var pts := PackedVector2Array([
			Vector2(tip.x - d * arm_w, tip.y - arm_h),
			tip,
			Vector2(tip.x - d * arm_w, tip.y + arm_h),
		])
		draw_polyline(pts, Color(glow_col.r, glow_col.g, glow_col.b, glow_col.a * 0.42), thickness + 5.5, true)
		draw_polyline(pts, glow_col, thickness + 2.5, true)
		draw_polyline(pts, col, thickness, true)
		draw_circle(tip, thickness * 0.52, col)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 14.0 or h < 24.0:
			return
		var cy: float = h * 0.5
		var d: float = float(dir)
		var pulse: float = (0.5 + 0.5 * sin(_t * 2.8)) if _enabled else 0.0
		var alpha_mul: float = 1.0 if _enabled else 0.30

		# Siluet sayap cyber-glass aerodinamis dengan cekungan (concave notch) di sisi dalam
		var top_y: float = 9.0
		var bot_y: float = h - 9.0
		var x_tip: float = 6.0 if dir < 0 else (w - 6.0)
		var x_sh: float = 25.0 if dir < 0 else (w - 25.0)
		var x_in: float = (w - 8.0) if dir < 0 else 8.0
		var poly := PackedVector2Array([
			Vector2(x_tip, cy),
			Vector2(x_sh, top_y),
			Vector2(x_in, top_y + 7.0),
			Vector2(x_in - d * 9.0, cy),
			Vector2(x_in, bot_y - 7.0),
			Vector2(x_sh, bot_y),
		])

		# Isi frosted glass translusen
		var bg_alpha: float = (0.56 + 0.22 * _hover_t + 0.16 * _press_t) * alpha_mul
		draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, bg_alpha))

		# Kilau kaca diagonal di separuh atas sayap
		var sheen := PackedVector2Array([
			poly[0],
			poly[1],
			poly[2],
			poly[3],
		])
		var sheen_alpha: float = (0.10 + 0.14 * _hover_t + 0.18 * _press_t) * alpha_mul
		draw_colored_polygon(sheen, Color(accent.r, accent.g, accent.b, sheen_alpha))

		# Multi-layer neon rim glow (aman tidak terpotong batas Control)
		var loop := poly.duplicate()
		loop.append(poly[0])
		var outer_a: float = (0.12 + 0.06 * pulse + 0.14 * _hover_t) * alpha_mul
		var mid_a: float = (0.28 + 0.10 * pulse + 0.22 * _hover_t) * alpha_mul
		var rim_col: Color = accent.lerp(Color(1.0, 1.0, 1.0), 0.20 + 0.35 * _hover_t + 0.45 * _press_t)
		rim_col.a = (0.85 + 0.15 * _hover_t) * alpha_mul
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, outer_a), 8.0, true)
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, mid_a), 4.0, true)
		draw_polyline(loop, rim_col, 1.7, true)

		# Aksen tick sudut HUD kecil (emas-putih lembut selaras judul & dot aktif)
		var tick_col := Color(1.0, 0.90, 0.42, 0.85 * alpha_mul)
		var tick_dx: float = -d * 5.0
		draw_line(Vector2(x_sh, top_y + 1.5), Vector2(x_sh + tick_dx, top_y + 4.5), tick_col, 2.0, true)
		draw_line(Vector2(x_sh, bot_y - 1.5), Vector2(x_sh + tick_dx, bot_y - 4.5), tick_col, 2.0, true)

		# Hero Double-Chevron holografik bercahaya (« / »)
		var shift: float = d * (pulse * 1.6 + _hover_t * 2.5 + _press_t * 3.5)
		var primary_x: float = w * 0.5 + d * 4.0 + shift
		var primary_glow := Color(accent.r, accent.g, accent.b, (0.35 + 0.25 * _hover_t) * alpha_mul)
		var primary_core := Color(0.96, 0.99, 1.0, alpha_mul)
		_draw_chevron(Vector2(primary_x, cy), 11.5, 15.0, 3.2, primary_core, primary_glow)

		var echo_x: float = primary_x - d * (10.5 + pulse * 0.8)
		var echo_col: Color = accent.lightened(0.35)
		echo_col.a = (0.58 + 0.22 * pulse + 0.20 * _hover_t) * alpha_mul
		var echo_glow := Color(accent.r, accent.g, accent.b, 0.22 * alpha_mul)
		_draw_chevron(Vector2(echo_x, cy), 8.5, 10.5, 2.0, echo_col, echo_glow)


class RankButton extends Control:
	signal pressed
	var _down: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_down = (ev as InputEventMouseButton).pressed
			if not _down:
				pressed.emit()
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var R: float = minf(size.x, size.y) * 0.5 - 3.0
		var hex := PackedVector2Array()
		for i in range(6):
			var a: float = deg_to_rad(60.0 * float(i) + 30.0)
			hex.append(c + Vector2(cos(a), sin(a)) * R)
		draw_colored_polygon(hex, Color(0.08, 0.14, 0.28, 0.95) if not _down else Color(0.16, 0.24, 0.44, 0.98))
		var loop := hex.duplicate()
		loop.append(hex[0])
		draw_polyline(loop, Color(1.0, 0.82, 0.22, 0.95), 3.0, true)

		# Piala emas di tengah heksagon
		var gold := Color(1.0, 0.82, 0.22)
		var gold_hi := Color(1.0, 0.95, 0.62)
		var cup := PackedVector2Array([
			c + Vector2(-8.5, -8.5),
			c + Vector2(8.5, -8.5),
			c + Vector2(6.2, 1.8),
			c + Vector2(0.0, 5.2),
			c + Vector2(-6.2, 1.8),
		])
		draw_colored_polygon(cup, gold)
		var cup_loop := cup.duplicate()
		cup_loop.append(cup[0])
		draw_polyline(cup_loop, gold_hi, 1.5, true)
		# Pegangan kiri & kanan piala
		draw_arc(c + Vector2(-8.8, -4.5), 3.4, deg_to_rad(90.0), deg_to_rad(270.0), 12, gold, 2.0, true)
		draw_arc(c + Vector2(8.8, -4.5), 3.4, deg_to_rad(-90.0), deg_to_rad(90.0), 12, gold, 2.0, true)
		# Tangkai & alas piala
		draw_line(c + Vector2(0.0, 5.2), c + Vector2(0.0, 9.2), gold, 2.6, true)
		draw_line(c + Vector2(-6.5, 9.8), c + Vector2(6.5, 9.8), gold_hi, 2.8, true)

# ---------------------------------------------------------------- Ikon koin / permata
class CurrencyIcon extends Control:
	var kind: String = "coin"

	func _init(k: String = "coin") -> void:
		kind = k
		custom_minimum_size = Vector2(34, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var R: float = minf(size.x, size.y) * 0.5 - 1.0
		if kind == "gem":
			var pts := PackedVector2Array([c + Vector2(0, -R), c + Vector2(R * 0.92, -R * 0.15), c + Vector2(0, R), c + Vector2(-R * 0.92, -R * 0.15)])
			draw_colored_polygon(pts, Color(0.22, 0.82, 1.0))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -R), c + Vector2(R * 0.92, -R * 0.15), c + Vector2(0, -R * 0.15)]), Color(0.70, 0.96, 1.0))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -R * 0.15), c + Vector2(0, R), c + Vector2(-R * 0.92, -R * 0.15)]), Color(0.10, 0.52, 0.86))
			var loop := pts.duplicate()
			loop.append(pts[0])
			draw_polyline(loop, Color(1, 1, 1, 0.9), 1.8, true)
		else:
			draw_circle(c, R, Color(0.72, 0.40, 0.04))
			draw_circle(c, R - 1.5, Color(1.0, 0.78, 0.14))
			draw_arc(c, R * 0.66, 0.0, TAU, 28, Color(0.80, 0.50, 0.06), 2.2, true)
			draw_arc(c, R * 0.82, deg_to_rad(200.0), deg_to_rad(300.0), 10, Color(1, 1, 1, 0.7), 2.0, true)

# ---------------------------------------------------------------- Tombol MAIN Hexagon-Bullet 3D Futuristik
class HexBulletButton extends Button:
	var bg_col: Color = Color(0.14, 0.72, 0.44)
	var rim_col: Color = Color(0.55, 1.0, 0.76)
	var selected_glow: bool = true
	var _lbl: Label = null

	func _init(txt: String = "MAIN ▷", bg: Color = Color(0.14, 0.72, 0.44), fs: int = 21, min_sz: Vector2 = Vector2(232, 52), rim: Color = Color(0.55, 1.0, 0.76)) -> void:
		text = txt
		bg_col = bg
		rim_col = rim
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = min_sz
		flat = true
		# Sembunyikan teks bawaan Button (yang tergambar di bawah _draw) dan pakai child Label di atas poligon 3D
		add_theme_font_size_override("font_size", fs)
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
		add_theme_constant_override("outline_size", 0)
		var empty_sb := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty_sb)
		add_theme_stylebox_override("hover", empty_sb)
		add_theme_stylebox_override("pressed", empty_sb)
		add_theme_stylebox_override("focus", empty_sb)

		_lbl = Label.new()
		_lbl.text = txt
		_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_lbl.offset_top = -3.0
		_lbl.offset_bottom = -3.0
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl.add_theme_font_size_override("font_size", fs)
		_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
		_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.14, 0.96))
		_lbl.add_theme_constant_override("outline_size", 6)
		_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
		_lbl.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func set_palette(bg: Color, rim: Color, is_sel: bool) -> void:
		bg_col = bg
		rim_col = rim
		selected_glow = is_sel
		queue_redraw()

	func _hex_poly(x0: float, y0: float, w: float, h: float, ch_l: float, ch_r: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(x0, y0 + h * 0.5),
			Vector2(x0 + ch_l, y0),
			Vector2(x0 + w - ch_r, y0),
			Vector2(x0 + w, y0 + h * 0.5),
			Vector2(x0 + w - ch_r, y0 + h),
			Vector2(x0 + ch_l, y0 + h),
		])

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 16.0:
			return
		var pressed_now: bool = is_pressed()
		var hovered_now: bool = is_hovered()
		if _lbl != null:
			if _lbl.text != text:
				_lbl.text = text
			var ty: float = 0.0 if pressed_now else -3.0
			_lbl.offset_top = ty
			_lbl.offset_bottom = ty
		var depth: float = 2.0 if pressed_now else 5.0
		var y_off: float = 3.0 if pressed_now else 0.0
		var body_h: float = maxf(14.0, h - 6.0)
		var pad_x: float = 3.0
		var body_w: float = w - pad_x * 2.0
		var ch_l: float = body_h * 0.40
		var ch_r: float = body_h * 0.48

		# 1. Outer futuristic neon aura
		if selected_glow or hovered_now:
			var glow_a: float = 0.26 if hovered_now else 0.18
			var glow_poly := _hex_poly(pad_x - 2.5, y_off - 1.5, body_w + 5.0, body_h + depth + 3.0, ch_l + 2.0, ch_r + 2.0)
			draw_colored_polygon(glow_poly, Color(rim_col.r, rim_col.g, rim_col.b, glow_a))

		# 2. 3D extruded dark metallic base (memberi efek tebal 3D)
		var base_poly := _hex_poly(pad_x, y_off + depth, body_w, body_h, ch_l, ch_r)
		draw_colored_polygon(base_poly, bg_col.darkened(0.58))
		var base_loop := base_poly.duplicate()
		base_loop.append(base_poly[0])
		draw_polyline(base_loop, rim_col.darkened(0.38), 1.8, true)

		# 3. Main hexagon-bullet face
		var face_col: Color = bg_col.lightened(0.14) if hovered_now else (bg_col.darkened(0.10) if pressed_now else bg_col)
		var face_poly := _hex_poly(pad_x, y_off, body_w, body_h, ch_l, ch_r)
		draw_colored_polygon(face_poly, face_col)

		# 4. 3D top specular gloss half (efek bevel kaca/logam futuristik)
		var mid_y: float = y_off + body_h * 0.46
		var top_gloss := PackedVector2Array([
			Vector2(pad_x + 3.0, mid_y),
			Vector2(pad_x + ch_l + 1.0, y_off + 2.0),
			Vector2(pad_x + body_w - ch_r - 1.0, y_off + 2.0),
			Vector2(pad_x + body_w - 3.0, mid_y),
		])
		draw_colored_polygon(top_gloss, Color(1.0, 1.0, 1.0, 0.26 if selected_glow else 0.15))

		# 5. 3D bottom metallic shading strip
		var bot_y: float = y_off + body_h * 0.56
		var bot_shade := PackedVector2Array([
			Vector2(pad_x + 4.0, bot_y),
			Vector2(pad_x + body_w - 4.0, bot_y),
			Vector2(pad_x + body_w - ch_r - 1.0, y_off + body_h - 2.0),
			Vector2(pad_x + ch_l + 1.0, y_off + body_h - 2.0),
		])
		draw_colored_polygon(bot_shade, Color(0.0, 0.02, 0.08, 0.28))

		# 6. Inner cyber frame & left/right tactical chevrons
		var inner_poly := _hex_poly(pad_x + 5.0, y_off + 4.0, body_w - 10.0, body_h - 8.0, ch_l - 3.0, ch_r - 3.0)
		var inner_loop := inner_poly.duplicate()
		inner_loop.append(inner_poly[0])
		draw_polyline(inner_loop, Color(1.0, 1.0, 1.0, 0.24 if selected_glow else 0.12), 1.2, true)

		var cy: float = y_off + body_h * 0.5
		var chev_col := Color(1.0, 1.0, 1.0, 0.58 if selected_glow else 0.30)
		draw_polyline(PackedVector2Array([
			Vector2(pad_x + 12.0, cy - 6.0),
			Vector2(pad_x + 18.0, cy),
			Vector2(pad_x + 12.0, cy + 6.0),
		]), chev_col, 2.0, true)
		draw_polyline(PackedVector2Array([
			Vector2(pad_x + body_w - 14.0, cy - 6.0),
			Vector2(pad_x + body_w - 8.0, cy),
			Vector2(pad_x + body_w - 14.0, cy + 6.0),
		]), chev_col, 2.0, true)

		# 7. Crisp top specular highlight line + outer neon rim
		draw_line(
			Vector2(pad_x + ch_l + 6.0, y_off + 2.5),
			Vector2(pad_x + body_w - ch_r - 6.0, y_off + 2.5),
			Color(1.0, 1.0, 1.0, 0.78 if selected_glow else 0.42),
			2.0,
			true
		)
		var rim_loop := face_poly.duplicate()
		rim_loop.append(face_poly[0])
		var rim_w: float = 2.8 if (selected_glow or hovered_now) else 1.9
		var draw_rim: Color = rim_col.lightened(0.20) if hovered_now else rim_col
		draw_polyline(rim_loop, draw_rim, rim_w, true)

# ---------------------------------------------------------------- Pita heksagon "GAME MODES"
class HexBanner extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(260, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var ch: float = h * 0.5
		var outer := PackedVector2Array([Vector2(0, h * 0.5), Vector2(ch, 0), Vector2(w - ch, 0), Vector2(w, h * 0.5), Vector2(w - ch, h), Vector2(ch, h)])
		draw_colored_polygon(outer, Color(0.03, 0.12, 0.30, 0.94))
		var l1 := outer.duplicate()
		l1.append(outer[0])
		draw_polyline(l1, Color(0.30, 0.90, 1.0, 0.95), 3.0, true)
		var inner := PackedVector2Array([Vector2(8, h * 0.5), Vector2(ch + 2, 5), Vector2(w - ch - 2, 5), Vector2(w - 8, h * 0.5), Vector2(w - ch - 2, h - 5), Vector2(ch + 2, h - 5)])
		var l2 := inner.duplicate()
		l2.append(inner[0])
		draw_polyline(l2, Color(0.30, 0.90, 1.0, 0.30), 1.5, true)

# ---------------------------------------------------------------- Logo THE CUP TIP bersayap emas & mahkota
class WingedLogoArt extends Control:
	var _t: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(360, 74)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.54
		var gold := Color(1.0, 0.80, 0.16)
		var gold_hi := Color(1.0, 0.94, 0.56)
		var orange := Color(1.0, 0.48, 0.08)
		# Sayap emas kiri & kanan (3 bulu bertingkat)
		for side in [-1.0, 1.0]:
			for wi in range(3):
				var y_off: float = -10.0 + float(wi) * 10.0
				var reach: float = 158.0 - float(wi) * 18.0
				var pts := PackedVector2Array([
					Vector2(cx + side * 78.0, cy + y_off - 4.0),
					Vector2(cx + side * reach, cy + y_off - 10.0),
					Vector2(cx + side * (reach - 14.0), cy + y_off + 2.0),
					Vector2(cx + side * 74.0, cy + y_off + 5.0),
				])
				draw_colored_polygon(pts, gold if wi == 0 else (orange if wi == 2 else gold_hi))
		# Mahkota emas di atas logo
		var cr_y: float = cy - 26.0 + sin(_t * 2.8) * 1.5
		var crown := PackedVector2Array([
			Vector2(cx + 26.0, cr_y + 10.0),
			Vector2(cx + 20.0, cr_y - 4.0),
			Vector2(cx + 31.0, cr_y + 2.0),
			Vector2(cx + 38.0, cr_y - 9.0),
			Vector2(cx + 45.0, cr_y + 2.0),
			Vector2(cx + 56.0, cr_y - 4.0),
			Vector2(cx + 50.0, cr_y + 10.0),
		])
		draw_colored_polygon(crown, gold)
		draw_polyline(PackedVector2Array([crown[0], crown[1], crown[2], crown[3], crown[4], crown[5], crown[6], crown[0]]), gold_hi, 1.6, true)
		# Cahaya biru-emas di belakang teks
		draw_circle(Vector2(cx, cy), 46.0, Color(0.18, 0.78, 1.0, 0.14))


# ---------------------------------------------------------------- Latar Poster Mode (Cyberpunk Chamfered Card)
# Bar HUD bersegmen
class HudBar extends Control:
	var fill: float = 0.5
	var col: Color = Color(0.18, 0.88, 1.0)
	func _init() -> void:
		custom_minimum_size = Vector2(0, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var n: int = 12
		var gap: float = 3.0
		var w: float = (size.x - gap * float(n - 1)) / float(n)
		for i in range(n):
			var on: bool = float(i + 1) / float(n) <= fill + 0.001
			var c: Color = col if on else Color(col.r, col.g, col.b, 0.16)
			var x: float = float(i) * (w + gap)
			draw_rect(Rect2(x, 0.0, w, size.y), c)

# Pojok-pojok siku HUD futuristik
class HudFrame extends Control:
	var col: Color = Color(0.18, 0.88, 1.0)
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var L: float = 16.0
		var w: float = 2.0
		var r := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		var a: Vector2 = r.position
		var b: Vector2 = r.position + Vector2(r.size.x, 0)
		var c: Vector2 = r.position + r.size
		var d: Vector2 = r.position + Vector2(0, r.size.y)
		draw_polyline(PackedVector2Array([a + Vector2(0, L), a, a + Vector2(L, 0)]), col, w)
		draw_polyline(PackedVector2Array([b + Vector2(-L, 0), b, b + Vector2(0, L)]), col, w)
		draw_polyline(PackedVector2Array([c + Vector2(0, -L), c, c + Vector2(-L, 0)]), col, w)
		draw_polyline(PackedVector2Array([d + Vector2(L, 0), d, d + Vector2(0, -L)]), col, w)

class ModePosterArt extends Control:
	var top_col: Color
	var bot_col: Color
	var accent: Color
	var theme_id: String
	var is_open: bool
	var is_selected: bool = false
	var has_poster_bg: bool = false
	var _t: float = 0.0

	func _init(tc: Color, bc: Color, ac: Color, tid: String, open_flag: bool) -> void:
		top_col = tc
		bot_col = bc
		accent = ac
		theme_id = tid
		is_open = open_flag
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _chamfer_poly(rect: Rect2, cut: float) -> PackedVector2Array:
		var x0: float = rect.position.x
		var y0: float = rect.position.y
		var x1: float = rect.end.x
		var y1: float = rect.end.y
		return PackedVector2Array([
			Vector2(x0 + cut, y0),
			Vector2(x1 - cut, y0),
			Vector2(x1, y0 + cut),
			Vector2(x1, y1 - cut),
			Vector2(x1 - cut, y1),
			Vector2(x0 + cut, y1),
			Vector2(x0, y1 - cut),
			Vector2(x0, y0 + cut),
		])

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x <= 2.0 or sz.y <= 2.0:
			return
		if has_poster_bg:
			for i in range(6):
				var yf2: float = 0.54 + float(i) * 0.078
				var a2: float = float(i + 1) * 0.145
				draw_rect(Rect2(0.0, sz.y * yf2, sz.x, sz.y * 0.09), Color(0.02, 0.04, 0.10, a2))
			var poly2: PackedVector2Array = _chamfer_poly(Rect2(2.0, 2.0, sz.x - 4.0, sz.y - 4.0), 18.0)
			var closed2 := PackedVector2Array(poly2)
			closed2.append(poly2[0])
			var glow_a2: float = 0.50 if is_selected else 0.28
			var core_col2: Color = accent.lightened(0.35) if is_selected else accent
			draw_polyline(closed2, Color(accent.r, accent.g, accent.b, glow_a2), 8.0 if is_selected else 5.0, true)
			draw_polyline(closed2, core_col2, 3.0 if is_selected else 2.2, true)
			return
		# 1. Gradasi vertikal kaya warna per mode
		var steps: int = 16
		var tc: Color = top_col if is_open else top_col.darkened(0.45)
		var bc: Color = bot_col if is_open else bot_col.darkened(0.45)
		for i in range(steps):
			var f0: float = float(i) / float(steps)
			var f1: float = float(i + 1) / float(steps)
			var col: Color = tc.lerp(bc, f0)
			draw_rect(Rect2(0.0, sz.y * f0, sz.x, sz.y * (f1 - f0) + 1.5), col)

		# 2. Sorotan cahaya radial di belakang karakter
		var ctr := Vector2(sz.x * 0.5, sz.y * 0.42)
		var pulse: float = 0.88 + 0.12 * sin(_t * 2.4)
		for ri in range(4):
			var rad: float = sz.x * (0.58 - float(ri) * 0.11) * pulse
			draw_circle(ctr, rad, Color(accent.r, accent.g, accent.b, 0.08 + float(ri) * 0.04))

		# 3. Siluet gedung cyberpunk di sisi kiri & kanan
		var city_col := Color(bc.r * 0.5, bc.g * 0.5, bc.b * 0.7, 0.55)
		draw_rect(Rect2(6.0, sz.y * 0.24, 24.0, sz.y * 0.34), city_col)
		draw_rect(Rect2(32.0, sz.y * 0.30, 18.0, sz.y * 0.28), city_col)
		draw_rect(Rect2(sz.x - 30.0, sz.y * 0.22, 24.0, sz.y * 0.36), city_col)
		draw_rect(Rect2(sz.x - 52.0, sz.y * 0.31, 18.0, sz.y * 0.27), city_col)

		# 4. Lantai arena glowing di bawah kaki karakter
		draw_rect(Rect2(0.0, sz.y * 0.55, sz.x, sz.y * 0.05), Color(accent.r, accent.g, accent.b, 0.24))
		draw_line(Vector2(10.0, sz.y * 0.57), Vector2(sz.x - 10.0, sz.y * 0.57), Color(accent.r, accent.g, accent.b, 0.62), 2.0, true)

		# 5. Ikon / Efek Tema Unik per Mode
		if theme_id == "tdm":
			draw_arc(ctr + Vector2(0, -16), sz.x * 0.24, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, 0.35), 3.0, true)
			draw_line(Vector2(0.0, sz.y * 0.18), Vector2(sz.x, sz.y * 0.34), Color(accent.r, accent.g, accent.b, 0.18), 3.0, true)
		elif theme_id == "bomb":
			var bc_pos := Vector2(sz.x * 0.52, sz.y * 0.22)
			draw_circle(bc_pos, 24.0, Color(0.08, 0.08, 0.12, 0.92))
			draw_arc(bc_pos, 24.0, 0.0, TAU, 32, Color(1.0, 0.56, 0.14, 0.78), 2.5, true)
			draw_circle(bc_pos + Vector2(18, -22), 7.0 + sin(_t * 14.0) * 2.5, Color(1.0, 0.88, 0.24, 0.92))
		elif theme_id == "flags":
			var px: float = sz.x * 0.52
			draw_line(Vector2(px, sz.y * 0.15), Vector2(px, sz.y * 0.54), Color(1.0, 0.86, 0.30, 0.88), 3.5, true)
			var wave: float = sin(_t * 3.8) * 5.0
			var fl := PackedVector2Array([
				Vector2(px, sz.y * 0.16),
				Vector2(px + 54.0, sz.y * 0.20 + wave),
				Vector2(px + 50.0, sz.y * 0.32 + wave),
				Vector2(px, sz.y * 0.30),
			])
			draw_colored_polygon(fl, Color(0.18, 0.56, 1.0, 0.88))
		elif theme_id == "kill":
			var kc := Vector2(sz.x * 0.50, sz.y * 0.26)
			draw_arc(kc, 30.0, 0.0, TAU, 40, Color(1.0, 0.36, 0.72, 0.65), 3.0, true)
			draw_line(kc + Vector2(-42, 0), kc + Vector2(42, 0), Color(1.0, 0.42, 0.76, 0.55), 2.2, true)
			draw_line(kc + Vector2(0, -42), kc + Vector2(0, 42), Color(1.0, 0.42, 0.76, 0.55), 2.2, true)
		elif theme_id == "fortress":
			draw_rect(Rect2(sz.x * 0.20, sz.y * 0.34, sz.x * 0.60, sz.y * 0.14), Color(accent.r, accent.g, accent.b, 0.22))
			for fi in range(3):
				var fx: float = sz.x * (0.28 + float(fi) * 0.22)
				draw_line(Vector2(fx, sz.y * 0.34), Vector2(fx, sz.y * 0.14), Color(1, 0.92, 0.65, 0.52), 2.5, true)
				draw_line(Vector2(fx, sz.y * 0.17), Vector2(fx + 20.0, sz.y * 0.19), Color(accent.r, accent.g, accent.b, 0.65), 5.5, true)
		elif theme_id == "koth":
			draw_arc(ctr, sz.x * (0.26 + sin(_t * 2.5) * 0.03), 0.0, TAU, 40, Color(1.0, 0.86, 0.18, 0.52), 3.0, true)
		elif theme_id == "zombie":
			for zi in range(3):
				var zr: float = sz.x * (0.12 + float(zi) * 0.11 + fmod(_t * 0.08, 0.08))
				draw_arc(ctr, zr, 0.0, TAU, 32, Color(0.32, 1.0, 0.38, 0.34), 2.2, true)
		elif theme_id == "bossraid":
			var ang: float = _t * 1.5
			draw_arc(ctr, sz.x * 0.24, 0.0, TAU, 36, Color(1.0, 0.34, 0.18, 0.48), 3.0, true)
			draw_line(ctr, ctr + Vector2(cos(ang), sin(ang)) * sz.x * 0.42, Color(1.0, 0.20, 0.32, 0.58), 4.0, true)
		elif theme_id == "tank":
			var tang: float = sin(_t * 1.1) * 0.45
			draw_rect(Rect2(ctr.x - 32.0, ctr.y - 36.0, 64.0, 30.0), Color(accent.r, accent.g, accent.b, 0.34))
			draw_line(ctr + Vector2(0, -21), ctr + Vector2(0, -21) + Vector2(cos(tang), sin(tang)) * 52.0, Color(1.0, 0.88, 0.34, 0.65), 5.0, true)
		elif theme_id == "br":
			for bi in range(2):
				var brr: float = sz.x * (0.20 + float(bi) * 0.14)
				draw_arc(ctr, brr, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.34), 2.5, true)
		elif theme_id == "racing":
			draw_line(Vector2(sz.x * 0.08, sz.y * 0.24), Vector2(sz.x * 0.92, sz.y * 0.24), Color(1.0, 0.84, 0.18, 0.32), 4.0, true)
		elif theme_id == "ranked":
			draw_arc(ctr, sz.x * 0.26, 0.0, TAU, 36, Color(1.0, 0.78, 0.18, 0.38), 3.0, true)
		elif theme_id == "tournament":
			draw_arc(ctr, sz.x * 0.24, 0.0, TAU, 36, Color(0.18, 0.96, 0.56, 0.38), 3.0, true)

		# 6. Vignette gelap bagian bawah agar judul & tombol PLAY kontras maksimal
		for i in range(6):
			var yf: float = 0.56 + float(i) * 0.075
			var a: float = float(i + 1) * 0.13
			draw_rect(Rect2(0.0, sz.y * yf, sz.x, sz.y * 0.09), Color(0.02, 0.04, 0.10, a))

		# 7. Bingkai Chamfer Neon Cyberpunk (Outer Glow + Bright Core Stroke)
		var poly: PackedVector2Array = _chamfer_poly(Rect2(2.0, 2.0, sz.x - 4.0, sz.y - 4.0), 18.0)
		var closed := PackedVector2Array(poly)
		closed.append(poly[0])
		var glow_a: float = 0.45 if is_selected else 0.24
		var core_col: Color = accent.lightened(0.32) if is_selected else accent
		draw_polyline(closed, Color(accent.r, accent.g, accent.b, glow_a), 8.0 if is_selected else 5.0, true)
		draw_polyline(closed, core_col, 3.0 if is_selected else 2.2, true)


# ---------------------------------------------------------------- Setup & Routing
func _ready() -> void:
	_home = _build_home()
	add_child(_home)
	_profile_page = ProfilePageScript.new()
	_profile_page.visible = false
	add_child(_profile_page)
	_profile_page.back_requested.connect(show_home)
	_profile_page.settings_requested.connect(_toggle_settings)
	_profile_page.profile_updated.connect(func():
		if _prof_name_l != null:
			_prof_name_l.text = PlayerProfile.player_name()
		_refresh()
	)
	_profile_page.color_selected.connect(func(ci: int):
		_state["pc"] = ci
		_state["ec"] = TeamColors.enemy_for(ci)
		_refresh()
		colors_changed.emit(int(_state["pc"]), int(_state["ec"]))
	)
	var rc_init: Node = get_node_or_null("/root/RankingClient")
	if rc_init != null:
		if rc_init.has_signal("profile_bootstrapped") and not rc_init.profile_bootstrapped.is_connected(_on_rc_profile_updated):
			rc_init.profile_bootstrapped.connect(_on_rc_profile_updated)
		if rc_init.has_signal("profile_synced") and not rc_init.profile_synced.is_connected(_on_rc_profile_updated):
			rc_init.profile_synced.connect(_on_rc_profile_updated)
		if rc_init.has_signal("leaderboard_loaded") and not rc_init.leaderboard_loaded.is_connected(_on_rc_data_synced):
			rc_init.leaderboard_loaded.connect(_on_rc_data_synced)
		if rc_init.has_signal("shop_loaded") and not rc_init.shop_loaded.is_connected(_on_rc_data_synced):
			rc_init.shop_loaded.connect(_on_rc_data_synced)
		if rc_init.has_signal("missions_loaded") and not rc_init.missions_loaded.is_connected(_on_rc_missions_synced):
			rc_init.missions_loaded.connect(_on_rc_missions_synced)
		if rc_init.has_signal("item_purchased"):
			rc_init.connect("item_purchased", func(_ok: bool, _id: String, _msg: String): _refresh_profile_header())
		if rc_init.has_signal("mission_claimed"):
			rc_init.connect("mission_claimed", func(_ok: bool, _mid: String, _xp: int, _rp: int):
				_refresh_profile_header()
				_refresh_lobby_badges()
			)
	_build_registered_lobbies()
	show_home()

func _refresh_profile_header() -> void:
	if _prof_name_l != null:
		_prof_name_l.text = PlayerProfile.player_name()
	if _prof_lv_l != null:
		_prof_lv_l.text = "★ LV.%d" % PlayerProfile.level()
	if _prof_rank_l != null:
		_prof_rank_l.text = "· " + PlayerProfile.rank_title()
	if _coin_lbl != null:
		_coin_lbl.text = "VP %s" % PlayerWallet.fmt(PlayerProfile.vp_total())
	if _rp_lbl != null:
		_rp_lbl.text = "RP %s" % PlayerWallet.fmt(PlayerProfile.rank_points())
	if _prof_xp_fill != null:
		var rc_x: Node = get_node_or_null("/root/RankingClient")
		var xp_v: int = int(rc_x.get("local_xp")) if (rc_x != null and "local_xp" in rc_x) else 0
		var ratio: float = clampf(float(xp_v % 100) / 100.0, 0.08, 1.0)
		_prof_xp_fill.custom_minimum_size.x = 150.0 * ratio

func _on_rc_profile_updated(_ok: bool, _pl: Dictionary) -> void:
	_refresh_profile_header()
	_refresh()

func _on_rc_data_synced(_ok: bool, _data: Dictionary) -> void:
	_refresh_profile_header()
	_refresh_lobby_badges()
	_refresh()

func _on_rc_missions_synced(_ok: bool, _missions: Array, _day_key: String) -> void:
	_refresh_profile_header()
	_refresh_lobby_badges()
	_refresh()

func _refresh_lobby_badges() -> void:
	if _lobby_mission_btn != null:
		var rc_m: Node = get_node_or_null("/root/RankingClient")
		var claim_n: int = int(rc_m.claimable_missions_count()) if (rc_m != null and rc_m.has_method("claimable_missions_count")) else 0
		if _lobby_mission_btn.has_method("set_badge"):
			_lobby_mission_btn.set_badge(claim_n)

func _build_registered_lobbies() -> void:
	_lobbies.clear()
	for m in ModeRegistry.MODES:
		var mid: String = String(m["id"])
		var lpath: String = String(m.get("lobby_script", ""))
		if lpath == "":
			continue
		var script_res := load(lpath)
		if script_res == null:
			continue
		var lob: Control = script_res.new()
		# FitBox: bila isi lobi lebih tinggi dari layar, otomatis dikecilkan agar tombol START tidak pernah terpotong
		var fit: Control = LobbyKit.fit_box(lob)
		fit.visible = false
		add_child(fit)
		lob.back_requested.connect(show_home)
		lob.state_changed.connect(_on_lobby_state_changed)
		lob.start_mode_requested.connect(_on_lobby_start_requested)
		_lobbies[mid] = fit

func _on_lobby_state_changed(new_state: Dictionary) -> void:
	var old_pc: int = int(_state["pc"])
	var old_ec: int = int(_state["ec"])
	_state = new_state.duplicate()
	_refresh()
	if int(_state["pc"]) != old_pc or int(_state["ec"]) != old_ec:
		colors_changed.emit(int(_state["pc"]), int(_state["ec"]))

func _on_lobby_start_requested(mode_id: String, opts: Dictionary) -> void:
	_set_lobby_music(false)
	_mode_id = mode_id
	mode_options.emit(mode_id, opts)
	start_requested.emit(String(_state["map"]), String(_state["diff"]), int(_state["pc"]), int(_state["ec"]))

func _apply_language() -> void:
	if _lang_btn != null:
		_lang_btn.text = Loc.lang_label()
	if _modes_pill != null:
		_modes_pill.text = Loc.f("menu.modes_pill", [ModeRegistry.MODES.size()], "%d MODE")
	if _sec_lbl != null:
		_sec_lbl.text = Loc.t("menu.modes_header", "GAME MODES")
	if _hint != null:
		_hint.text = Loc.t("menu.hint", "PLAY · STRATEGY · VICTORY")
	for entry in _mode_cards:
		var m: Dictionary = entry["mode"]
		var mid: String = String(m["id"])
		var is_open: bool = bool(m["open"])
		var bl: Label = entry.get("badge_l", null)
		if bl != null:
			bl.text = Loc.t("mode.%s.badge" % mid, String(m["badge"]))
		var tl: Label = entry.get("title_l", null)
		if tl != null:
			tl.text = Loc.t("mode.%s.name" % mid, String(m["name"]))
		var sl: Label = entry.get("sub_l", null)
		if sl != null:
			sl.text = Loc.t("mode.%s.sub" % mid, String(m["sub"]))
		var cta: Button = entry.get("cta_btn", null)
		if cta != null:
			cta.text = Loc.t("menu.play", "PLAY ▶") if is_open else Loc.t("menu.soon", "SEGERA HADIR")
	_rerender_cards()
	_update_hud()
	for k in _lobbies.keys():
		Loc.translate_tree(_lobbies[k])

# Pil mata uang: ikon + angka + tombol "+" (toko belum tersedia)
func _currency_pill(kind: String, amount: int) -> Control:
	var pn := PanelContainer.new()
	pn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pn.custom_minimum_size = Vector2(0, 44)
	var rim: Color = Color(1.0, 0.80, 0.22, 0.88) if kind == "coin" else Color(NEON.r, NEON.g, NEON.b, 0.88)
	var sb: StyleBoxFlat = _neon_box(Color(0.03, 0.08, 0.20, 0.92), 22, rim, 2, 0.42)
	sb.content_margin_left = 8; sb.content_margin_right = 6
	sb.content_margin_top = 4; sb.content_margin_bottom = 4
	pn.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pn.add_child(hb)
	var ico := CurrencyIcon.new(kind)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ico)
	var prefix_txt: String = "VP " if kind == "coin" else "RP "
	var lbl := UiTheme.label(prefix_txt + PlayerWallet.fmt(amount), 15, Color(1, 1, 1), 4)
	lbl.custom_minimum_size = Vector2(72, 0)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if kind == "coin":
		_coin_lbl = lbl
	else:
		_rp_lbl = lbl
	hb.add_child(lbl)
	var plus := Button.new()
	plus.text = "+"
	plus.focus_mode = Control.FOCUS_NONE
	plus.custom_minimum_size = Vector2(28, 28)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.add_theme_font_size_override("font_size", 18)
	plus.add_theme_color_override("font_color", Color(1, 1, 1))
	for st in ["normal", "hover", "pressed"]:
		plus.add_theme_stylebox_override(st, _neon_box(Color(0.10, 0.64, 0.96) if st != "pressed" else Color(0.06, 0.42, 0.70), 14, Color(0.75, 0.96, 1.0), 2, 0.0))
	plus.pressed.connect(func():
		if kind == "coin":
			_open_sponsor_ad()
		else:
			show_ranking()
	)
	hb.add_child(plus)
	return pn

# Panel pengaturan (di bawah tombol roda gigi): bahasa + status mode
func _toggle_settings() -> void:
	if _settings_layer != null:
		_settings_layer.visible = not _settings_layer.visible
		return
	_settings_layer = Control.new()
	_settings_layer.top_level = true
	_settings_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_layer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_settings_layer.visible = false
	)
	add_child(_settings_layer)
	var pn := PanelContainer.new()
	pn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pn.offset_left = -330
	pn.offset_right = -14
	pn.offset_top = 82
	var sb: StyleBoxFlat = _neon_box(Color(0.03, 0.08, 0.18, 0.97), 18, NEON, 3, 0.55)
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 12; sb.content_margin_bottom = 14
	pn.add_theme_stylebox_override("panel", sb)
	_settings_layer.add_child(pn)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pn.add_child(vb)
	vb.add_child(UiTheme.label(Loc.t("menu.settings", "SETTINGS"), 20, Color(1.0, 0.90, 0.24), 5))
	_lang_btn = _fx_btn(Loc.lang_label(), Color(0.06, 0.16, 0.34), 16, Vector2(0, 46), NEON)
	_lang_btn.pressed.connect(func():
		Loc.cycle_lang()
		_apply_language()
	)
	vb.add_child(_lang_btn)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	_off_pill = UiTheme.pill("OFFLINE · AI", Color(0.08, 0.44, 0.30), Color(0.85, 1.0, 0.92))
	row.add_child(_off_pill)
	_modes_pill = UiTheme.pill(Loc.f("menu.modes_pill", [ModeRegistry.MODES.size()], "%d MODE"), Color(0.08, 0.16, 0.34), UiTheme.COL_GOLD)
	row.add_child(_modes_pill)

func show_missions() -> void:
	show_missions_page()

func _add_cyber_backdrop(ov: Control) -> void:
	var bg_col := ColorRect.new()
	bg_col.color = Color(0.015, 0.035, 0.11, 1.0)
	bg_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg_col)
	if ResourceLoader.exists("res://assets/submenu_bg.jpg"):
		var bg_tex := TextureRect.new()
		bg_tex.texture = load("res://assets/submenu_bg.jpg") as Texture2D
		bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ov.add_child(bg_tex)
	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.03, 0.10, 0.42)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(veil)

func _open_standalone_page(overlay_ref_name: String, page_script: Script) -> void:
	var cur: Control = get(overlay_ref_name) as Control
	if cur != null:
		cur.visible = true
		for ch in cur.get_children():
			if ch is MarginContainer:
				for sub in ch.get_children():
					if sub.has_method("refresh"):
						sub.refresh()
		return
	var ov := Control.new()
	ov.top_level = true
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ov)
	set(overlay_ref_name, ov)

	_add_cyber_backdrop(ov)

	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 28)
	mc.add_theme_constant_override("margin_right", 28)
	mc.add_theme_constant_override("margin_top", 16)
	mc.add_theme_constant_override("margin_bottom", 16)
	ov.add_child(mc)

	var pg: Control = page_script.new()
	pg.back_requested.connect(func(): ov.visible = false)
	mc.add_child(pg)

func show_missions_page() -> void:
	_open_standalone_page("_missions_overlay", MissionsPageScript)

func show_season_progress() -> void:
	_open_standalone_page("_season_overlay", SeasonProgressPageScript)

func show_workshop_page() -> void:
	_open_standalone_page("_workshop_overlay", WorkshopPageScript)


func show_ranking() -> void:
	if _ranking_overlay != null:
		_ranking_overlay.visible = true
		for ch in _ranking_overlay.get_children():
			if ch is VBoxContainer and ch.has_method("refresh_all"):
				ch.refresh_all()
			elif ch is MarginContainer:
				for sub in ch.get_children():
					if sub.has_method("refresh_all"):
						sub.refresh_all()
		return

	_ranking_overlay = Control.new()
	_ranking_overlay.top_level = true
	_ranking_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ranking_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_ranking_overlay)

	_add_cyber_backdrop(_ranking_overlay)

	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 28)
	mc.add_theme_constant_override("margin_right", 28)
	mc.add_theme_constant_override("margin_top", 16)
	mc.add_theme_constant_override("margin_bottom", 16)
	_ranking_overlay.add_child(mc)

	var panel := RankingPanelScript.new()
	panel.back_requested.connect(func(): _ranking_overlay.visible = false)
	mc.add_child(panel)

func show_profile() -> void:
	_home.visible = false
	if _settings_layer != null:
		_settings_layer.visible = false
	for k in _lobbies.keys():
		(_lobbies[k] as Control).visible = false
	if get_tree() != null:
		get_tree().call_group("menu_backdrop", "set_sub_dim", true)
	if _profile_page != null:
		_profile_page.visible = true
		if _profile_page.has_method("refresh"):
			_profile_page.refresh(int(_state["pc"]))

func _find_sfx() -> Node:
	var cur: Node = get_parent()
	while cur != null:
		if "_sfx" in cur and cur._sfx != null:
			return cur._sfx
		cur = cur.get_parent()
	return null

func _set_lobby_music(active: bool) -> void:
	var sfx_n: Node = _find_sfx()
	if sfx_n != null and sfx_n.has_method("set_lobby_bgm_active"):
		sfx_n.set_lobby_bgm_active(active)

func show_home() -> void:
	_home.visible = true
	if _profile_page != null:
		_profile_page.visible = false
	_refresh_profile_header()
	if get_tree() != null:
		get_tree().call_group("menu_backdrop", "set_sub_dim", false)
	if _settings_layer != null:
		_settings_layer.visible = false
	for k in _lobbies.keys():
		(_lobbies[k] as Control).visible = false
	_apply_language()
	if _lobby_mission_btn != null:
		var rc_m: Node = get_node_or_null("/root/RankingClient")
		var claim_n: int = int(rc_m.claimable_missions_count()) if (rc_m != null and rc_m.has_method("claimable_missions_count")) else 0
		if _lobby_mission_btn.has_method("set_badge"):
			_lobby_mission_btn.set_badge(claim_n)
	_refresh()
	_set_lobby_music(true)

func show_lobby() -> void:
	_set_lobby_music(true)
	_home.visible = false
	if _profile_page != null:
		_profile_page.visible = false
	if get_tree() != null:
		get_tree().call_group("menu_backdrop", "set_sub_dim", true)
	var opened: bool = false
	for k in _lobbies.keys():
		var vis: bool = (String(k) == _mode_id)
		(_lobbies[k] as Control).visible = vis
		if vis:
			opened = true
	if not opened and _lobbies.has("tdm"):
		(_lobbies["tdm"] as Control).visible = true
	_refresh()
	if _lobbies.has(_mode_id):
		Loc.translate_tree(_lobbies[_mode_id])
	_set_lobby_music(true)

func show_br() -> void:
	_mode_id = "br"
	show_lobby()

func _open_mode(mode_id: String) -> void:
	_mode_id = mode_id
	show_lobby()


# ---------------------------------------------------------------- BERANDA (CYBERPUNK ESPORTS LAYOUT)
func _build_home() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# 1. HEADER BAR (Profil Avatar Kiri · Logo THE CUP TIP Bersayap Tengah · Pill Bahasa & Mode Kanan)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(header)

	var prof_chip := PanelContainer.new()
	prof_chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var chip_sb: StyleBoxFlat = _neon_box(Color(0.03, 0.08, 0.20, 0.92), 18, Color(NEON.r, NEON.g, NEON.b, 0.88), 2, 0.50)
	chip_sb.content_margin_left = 7; chip_sb.content_margin_right = 14
	chip_sb.content_margin_top = 6; chip_sb.content_margin_bottom = 6
	prof_chip.add_theme_stylebox_override("panel", chip_sb)
	header.add_child(prof_chip)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 10)
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	prof_chip.add_child(ph)

	# Avatar lingkaran neon kompak (tidak pernah melar vertikal)
	var av_ring := PanelContainer.new()
	_avatar_ring = av_ring
	av_ring.custom_minimum_size = Vector2(54, 54)
	av_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	av_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	av_ring.add_theme_stylebox_override("panel", _neon_box(Color(0.06, 0.18, 0.44), 27, AvatarCatalog.frame_color(PlayerProfile.frame_id()), 3, 0.55))
	ph.add_child(av_ring)
	_avatar_tex = TextureRect.new()
	_avatar_tex.texture = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
	_avatar_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	av_ring.add_child(_avatar_tex)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 3)
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(pv)

	# Baris atas: Nama Player + Pill warna tim
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	name_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	pv.add_child(name_row)
	var pn := UiTheme.label(PlayerProfile.player_name(), 17, Color(1, 1, 1), 5)
	_prof_name_l = pn
	pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_row.add_child(pn)
	_home_color_label = UiTheme.pill("BIRU", Color(0.09, 0.24, 0.58), Color(1, 1, 1))
	_home_color_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_home_color_label)

	# Baris tengah: Badge Rank Emas + Keterangan Rank
	var rank_row := HBoxContainer.new()
	rank_row.add_theme_constant_override("separation", 6)
	rank_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	pv.add_child(rank_row)
	var lv_lbl := UiTheme.label("★ LV.%d" % PlayerProfile.level(), 12, Color(1.0, 0.86, 0.26), 4)
	_prof_lv_l = lv_lbl
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rank_row.add_child(lv_lbl)
	var pl := UiTheme.label("· " + PlayerProfile.rank_title(), 12, Color(0.56, 0.88, 1.0), 3)
	_prof_rank_l = pl
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rank_row.add_child(pl)

	# Mini XP bar neon tipis di bawah Rank
	var xp_bg := PanelContainer.new()
	xp_bg.custom_minimum_size = Vector2(152, 6)
	var xp_bg_sb := StyleBoxFlat.new()
	xp_bg_sb.bg_color = Color(0.04, 0.11, 0.24, 0.95)
	xp_bg_sb.set_corner_radius_all(3)
	xp_bg.add_theme_stylebox_override("panel", xp_bg_sb)
	pv.add_child(xp_bg)
	var xp_fill := ColorRect.new()
	_prof_xp_fill = xp_fill
	xp_fill.color = Color(0.18, 0.86, 1.0, 0.95)
	xp_fill.custom_minimum_size = Vector2(98, 4)
	xp_fill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	xp_fill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bg.add_child(xp_fill)
	UiTheme.ignore_mouse(prof_chip)
	UiTheme.make_tap(prof_chip, show_profile)

	# Kiri tepat di samping profil: dock futuristik MISI · RANK · SHOP
	var left_nav := HBoxContainer.new()
	left_nav.add_theme_constant_override("separation", 6)
	left_nav.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_nav.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(left_nav)

	var mission_btn := CyberNavBtn.new("misi", "MISI", Color(0.14, 0.94, 0.62))
	mission_btn.pressed.connect(show_missions_page)
	left_nav.add_child(mission_btn)
	_lobby_mission_btn = mission_btn

	var season_btn := CyberNavBtn.new("rank", "RANK", Color(1.0, 0.82, 0.20))
	season_btn.pressed.connect(show_season_progress)
	left_nav.add_child(season_btn)

	var shop_btn := CyberNavBtn.new("shop", "SHOP", Color(0.20, 0.88, 1.0))
	shop_btn.pressed.connect(show_workshop_page)
	left_nav.add_child(shop_btn)

	# Tengah: jika background res://assets/menu_bg.jpg tersedia (sudah punya logo THE CUP TIP · GAME MODES),
	# pakai spacer transparan agar logo di background menyatu tanpa bertumpuk; jika tidak, render logo prosedural.
	if ResourceLoader.exists("res://assets/menu_bg.jpg"):
		var logo_spacer := Control.new()
		logo_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		logo_spacer.custom_minimum_size = Vector2(260, 174)
		logo_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(logo_spacer)
	else:
		var logo_stack := VBoxContainer.new()
		logo_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		logo_stack.alignment = BoxContainer.ALIGNMENT_CENTER
		logo_stack.add_theme_constant_override("separation", 0)
		header.add_child(logo_stack)

		var logo_box := Control.new()
		logo_box.custom_minimum_size = Vector2(360, 62)
		logo_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		logo_stack.add_child(logo_box)
		var wing_art := WingedLogoArt.new()
		wing_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		logo_box.add_child(wing_art)
		var title := UiTheme.label("THE CUP TIP", 36, Color(1.0, 0.90, 0.24), 10)
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.78))
		title.add_theme_constant_override("shadow_offset_y", 4)
		logo_box.add_child(title)

		var ribbon := HexBanner.new()
		ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		logo_stack.add_child(ribbon)
		_sec_lbl = UiTheme.label(Loc.t("menu.modes_header", "GAME MODES"), 19, Color(0.95, 0.99, 1.0), 5)
		_sec_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_sec_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ribbon.add_child(_sec_lbl)


	# Kanan: pengaturan + piala ranking + koin + permata saja
	var right_pills := HBoxContainer.new()
	right_pills.add_theme_constant_override("separation", 6)
	right_pills.alignment = BoxContainer.ALIGNMENT_END
	right_pills.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(right_pills)
	var gear_btn := GearButton.new()
	gear_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gear_btn.pressed.connect(func(): _toggle_settings())
	right_pills.add_child(gear_btn)
	var rank_btn := RankButton.new()
	rank_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rank_btn.pressed.connect(show_ranking)
	right_pills.add_child(rank_btn)
	right_pills.add_child(_currency_pill("coin", PlayerProfile.vp_total()))
	right_pills.add_child(_currency_pill("gem", PlayerProfile.rank_points()))

	# 2. CAROUSEL 4-KARTU CYBERPUNK
	var car_row := HBoxContainer.new()
	car_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	car_row.add_theme_constant_override("separation", 8)
	root.add_child(car_row)

	_btn_prev = CyberArrowBtn.new(-1, NEON)
	_btn_prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_prev.pressed.connect(func(): _select_mode_card(_selected_mode_idx - 1))
	car_row.add_child(_btn_prev)

	_carousel_scroll = ScrollContainer.new()
	_carousel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carousel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_carousel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_carousel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_carousel_scroll.scroll_deadzone = 12
	car_row.add_child(_carousel_scroll)

	var track := HBoxContainer.new()
	track.size_flags_vertical = Control.SIZE_EXPAND_FILL
	track.add_theme_constant_override("separation", int(CARD_GAP))
	track.alignment = BoxContainer.ALIGNMENT_CENTER
	_carousel_scroll.add_child(track)

	_mode_cards.clear()
	for i in range(ModeRegistry.MODES.size()):
		var entry: Dictionary = _make_poster_card(ModeRegistry.MODES[i], i)
		_mode_cards.append(entry)
		track.add_child(entry["holder"])

	_btn_next = CyberArrowBtn.new(1, NEON)
	_btn_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_next.pressed.connect(func(): _select_mode_card(_selected_mode_idx + 1))
	car_row.add_child(_btn_next)

	# Panel keterangan mode bawah dihapus agar kartu turun rapi & pita GAME MODES terlihat penuh
	_hud_title = null
	_hud_cells.clear()

	# 3. BOTTOM CYBER DOCK BAR
	var dock := PanelContainer.new()
	var d_sb: StyleBoxFlat = _neon_box(Color(0.03, 0.06, 0.14, 0.88), 14, Color(NEON.r, NEON.g, NEON.b, 0.45), 2, 0.25)
	d_sb.content_margin_left = 18; d_sb.content_margin_right = 18
	d_sb.content_margin_top = 6; d_sb.content_margin_bottom = 6
	dock.add_theme_stylebox_override("panel", d_sb)
	root.add_child(dock)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	dock.add_child(foot)

	var left_deco := UiTheme.label("/////", 14, NEON, 3)
	foot.add_child(left_deco)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp_l)

	var dots_row := HBoxContainer.new()
	dots_row.add_theme_constant_override("separation", 6)
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(dots_row)
	_mode_dots.clear()
	for i in range(ModeRegistry.MODES.size()):
		var dot := Button.new()
		dot.focus_mode = Control.FOCUS_NONE
		dot.custom_minimum_size = Vector2(14, 10)
		var i_cap: int = i
		dot.pressed.connect(func(): _select_mode_card(i_cap))
		dots_row.add_child(dot)
		_mode_dots.append(dot)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp_r)

	_hint = UiTheme.label("PLAY · STRATEGY · VICTORY", 13, Color(0.46, 0.88, 1.0), 3)
	foot.add_child(_hint)
	return root

func _make_poster_card(m: Dictionary, idx: int) -> Dictionary:
	var is_open: bool = bool(m["open"])
	var accent: Color = m["accent"]

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, CARD_H)
	card.position = Vector2(CARD_PAD, CARD_PAD)
	card.size = Vector2(CARD_W, CARD_H)
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	card.add_theme_stylebox_override("panel", _neon_box(Color(0.03, 0.06, 0.14), 18, Color(accent.r, accent.g, accent.b, 0.6), 2, 0.25))

	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_child(layer)

	var mid_key: String = String(m["id"])
	var poster_path: String = "res://assets/modes/poster_%s.jpg" % mid_key
	var has_custom_poster: bool = ResourceLoader.exists(poster_path)
	if has_custom_poster:
		var p_tex := TextureRect.new()
		p_tex.texture = load(poster_path)
		p_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		p_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		p_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(p_tex)

	var art := ModePosterArt.new(m["top_col"], m["bot_col"], accent, String(m["theme"]), is_open)
	art.has_poster_bg = has_custom_poster
	layer.add_child(art)

	# Dual Buddy Portraits besar di tengah atas (otomatis sembunyi jika poster 3D kustom tersedia)
	var hero_tex := TextureRect.new()
	hero_tex.texture = UiTheme.PORTRAITS[int(m["portrait"])]
	hero_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rival_tex: TextureRect = null
	var rival_idx: int = int(m.get("rival_portrait", -1))
	if rival_idx >= 0:
		hero_tex.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		hero_tex.offset_left = -102.0
		hero_tex.offset_right = 16.0
		hero_tex.offset_top = -118.0
		hero_tex.offset_bottom = 34.0
		hero_tex.visible = not has_custom_poster
		layer.add_child(hero_tex)

		rival_tex = TextureRect.new()
		rival_tex.texture = UiTheme.PORTRAITS[rival_idx]
		rival_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rival_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rival_tex.flip_h = true
		rival_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rival_tex.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		rival_tex.offset_left = -16.0
		rival_tex.offset_right = 102.0
		rival_tex.offset_top = -114.0
		rival_tex.offset_bottom = 34.0
		rival_tex.visible = not has_custom_poster
		layer.add_child(rival_tex)
	else:
		hero_tex.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		hero_tex.offset_left = -74.0
		hero_tex.offset_right = 74.0
		hero_tex.offset_top = -120.0
		hero_tex.offset_bottom = 34.0
		hero_tex.visible = not has_custom_poster
		layer.add_child(hero_tex)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(margin)

	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 5)
	ov.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(ov)

	# Badge kategori atas gelap bergaya cyber
	var top_badge := UiTheme.pill(String(m["badge"]), Color(0.04, 0.08, 0.16, 0.88), accent.lightened(0.38))
	top_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(top_badge)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(spacer)

	var title_l := UiTheme.label(String(m["name"]), 28, Color(1, 1, 1), 8)
	title_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	title_l.add_theme_constant_override("shadow_offset_y", 3)
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(title_l)

	var sub_l := UiTheme.label(String(m["sub"]), 13, Color(0.90, 0.95, 1.0), 4)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.custom_minimum_size = Vector2(0, 36)
	sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(sub_l)

	# Tombol PLAY ▶ menyala sesuai warna signature tiap kartu (persis referensi!)
	var mode_id: String = String(m["id"])
	var mode_clean_name: String = String(m["name"]).replace("\n", " ")
	var cta_btn: Button
	if is_open:
		cta_btn = HexBulletButton.new(Loc.t("menu.play", "PLAY ▶"), accent.darkened(0.14), 21, Vector2(232, 52), accent.lightened(0.48))
	else:
		cta_btn = HexBulletButton.new(Loc.t("menu.soon", "SEGERA HADIR"), Color(0.12, 0.15, 0.24), 15, Vector2(232, 48), Color(0.40, 0.46, 0.60))
	cta_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cta_btn.pressed.connect(func():
		_select_mode_card(idx)
		if is_open:
			_open_mode(mode_id)
		else:
			_hint.text = "%s sedang disiapkan!" % mode_clean_name
	)
	ov.add_child(cta_btn)

	# Render kartu ke SubViewport (2x supaya tajam), tampilkan miring ke belakang lewat shader
	var vp_w: float = CARD_W + CARD_PAD * 2.0
	var vp_h: float = CARD_H + CARD_PAD * 2.0
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.size = Vector2i(int(vp_w * 2.0), int(vp_h * 2.0))
	vp.size_2d_override = Vector2i(int(vp_w), int(vp_h))
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(card)
	var holder := TextureRect.new()
	holder.texture = vp.get_texture()
	holder.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	holder.stretch_mode = TextureRect.STRETCH_SCALE
	holder.custom_minimum_size = Vector2(vp_w, vp_h)
	holder.pivot_offset = Vector2(vp_w * 0.5, vp_h)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	var sh := Shader.new()
	sh.code = TILT_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tilt", TILT_SIDE)
	holder.material = mat
	holder.add_child(vp)
	var mode_id2: String = mode_id
	var open2: bool = is_open
	holder.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _selected_mode_idx == idx:
				if open2:
					_open_mode(mode_id2)
			else:
				_select_mode_card(idx)
	)

	return {"card": card, "holder": holder, "vp": vp, "mat": mat, "tilt": TILT_SIDE, "art": art, "mode": m, "hero_tex": hero_tex, "rival_tex": rival_tex, "cta_btn": cta_btn, "badge_l": top_badge, "title_l": title_l, "sub_l": sub_l}

func _select_mode_card(idx: int) -> void:
	if _mode_cards.is_empty():
		return
	_selected_mode_idx = clampi(idx, 0, _mode_cards.size() - 1)
	_refresh_carousel()
	if _carousel_scroll != null:
		var vis_w: float = _carousel_scroll.size.x if _carousel_scroll.size.x > 100.0 else 1080.0
		var target_x: float = maxf(0.0, 6.0 + float(_selected_mode_idx) * (CARD_W + CARD_PAD * 2.0 + CARD_GAP) + (CARD_W + CARD_PAD * 2.0) * 0.5 - vis_w * 0.5)
		if _scroll_tween != null and _scroll_tween.is_valid():
			_scroll_tween.kill()
		_scroll_tween = create_tween()
		_scroll_tween.tween_property(_carousel_scroll, "scroll_horizontal", int(target_x), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _refresh_carousel() -> void:
	var pc: int = int(_state["pc"])
	var ec: int = int(_state["ec"])
	for i in range(_mode_cards.size()):
		var entry: Dictionary = _mode_cards[i]
		var card: PanelContainer = entry["card"]
		var art: ModePosterArt = entry["art"]
		var m: Dictionary = entry["mode"]
		var sel: bool = (i == _selected_mode_idx)
		var is_open: bool = bool(m["open"])
		var acc: Color = m["accent"]
		art.is_selected = sel
		art.set_process(sel)
		art.queue_redraw()
		var sb: StyleBoxFlat = _neon_box(Color(0.03, 0.06, 0.14), 18, acc.lightened(0.35) if sel else Color(acc.r, acc.g, acc.b, 0.55), 3 if sel else 2, 0.85 if sel else 0.25)
		if sel:
			sb.shadow_size = 18
		card.add_theme_stylebox_override("panel", sb)
		var cta: Button = entry.get("cta_btn", null)
		if cta != null and is_open:
			if cta.has_method("set_palette"):
				cta.set_palette(acc.darkened(0.08) if sel else acc.darkened(0.28), acc.lightened(0.50) if sel else acc.lightened(0.22), sel)
			else:
				_restyle_fx_btn(cta, acc.darkened(0.10) if sel else acc.darkened(0.24), acc.lightened(0.48))
		if i == 0:
			(entry["hero_tex"] as TextureRect).texture = UiTheme.PORTRAITS[pc]
			if entry["rival_tex"] != null:
				(entry["rival_tex"] as TextureRect).texture = UiTheme.PORTRAITS[ec]
	_apply_card_tilt()
	if _btn_prev != null:
		_btn_prev.set_active(_selected_mode_idx > 0)
	if _btn_next != null:
		_btn_next.set_active(_selected_mode_idx < _mode_cards.size() - 1)
	_update_hud()
	for i in range(_mode_dots.size()):
		var dot: Button = _mode_dots[i]
		var sel: bool = (i == _selected_mode_idx)
		dot.custom_minimum_size = Vector2(36 if sel else 12, 10)
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = UiTheme.COL_GOLD if sel else Color(0.55, 0.66, 0.86, 0.35)
		dsb.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("normal", dsb)
		dot.add_theme_stylebox_override("hover", dsb)
		dot.add_theme_stylebox_override("pressed", dsb)

# Kartu terpilih terang & penuh; kartu lain sedikit mengecil dan lebih redup (semua tetap datar).
func _apply_card_tilt() -> void:
	if _tilt_tween != null and _tilt_tween.is_valid():
		_tilt_tween.kill()
	_tilt_tween = create_tween().set_parallel(true)
	for i in range(_mode_cards.size()):
		var entry: Dictionary = _mode_cards[i]
		var sel: bool = (i == _selected_mode_idx)
		var vp: SubViewport = entry["vp"]
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if sel else SubViewport.UPDATE_ONCE
		var mat: ShaderMaterial = entry["mat"]
		var holder: Control = entry["holder"]
		var from_t: float = float(entry["tilt"])
		var to_t: float = TILT_SEL if sel else TILT_SIDE
		entry["tilt"] = to_t
		_tilt_tween.tween_method(func(v: float): mat.set_shader_parameter("tilt", v), from_t, to_t, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tilt_tween.tween_method(func(v: float): mat.set_shader_parameter("dim", v), float(mat.get_shader_parameter("dim") if mat.get_shader_parameter("dim") != null else 1.0), 1.0 if sel else 0.78, 0.28)
		_tilt_tween.tween_property(holder, "scale", Vector2.ONE * (1.0 if sel else 0.93), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _update_hud() -> void:
	if _hud_title == null or _mode_cards.is_empty():
		return
	var m: Dictionary = (_mode_cards[_selected_mode_idx] as Dictionary)["mode"]
	var acc: Color = m["accent"]
	var mid: String = String(m["id"])
	_hud_title.text = String(m["name"]).replace("\n", " ")
	_hud_title.add_theme_color_override("font_color", acc.lightened(0.45))
	var rows: Array = HUD_ROWS.get(mid, [["MODE", mid.to_upper(), -1.0], ["STATUS", "AKTIF", -1.0], ["AKSI", "-", 0.5], ["STRATEGI", "-", 0.5]])
	for i in range(_hud_cells.size()):
		var cell: Dictionary = _hud_cells[i]
		var row: Array = rows[i] if i < rows.size() else ["-", "-", -1.0]
		(cell["k"] as Label).text = String(row[0])
		(cell["v"] as Label).text = String(row[1])
		var bar: HudBar = cell["bar"]
		var f: float = float(row[2])
		bar.visible = f >= 0.0
		bar.fill = maxf(f, 0.0)
		bar.col = acc.lightened(0.2)
		bar.queue_redraw()

func _rerender_cards() -> void:
	for i in range(_mode_cards.size()):
		var vp: SubViewport = (_mode_cards[i] as Dictionary)["vp"]
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if i == _selected_mode_idx else SubViewport.UPDATE_ONCE

func _refresh() -> void:
	if _home_color_label == null:
		return
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	if _avatar_tex != null:
		_avatar_tex.texture = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
	if _avatar_ring != null:
		_avatar_ring.add_theme_stylebox_override("panel", _neon_box(Color(0.06, 0.18, 0.44), 27, AvatarCatalog.frame_color(PlayerProfile.frame_id()), 3, 0.55))
	_home_color_label.text = TeamColors.short_name(pc).to_upper()
	var hc_sb := UiTheme.comic_box(pp["main"], 12, UiTheme.COL_OUTLINE, 2, 4)
	hc_sb.content_margin_left = 10; hc_sb.content_margin_right = 10
	hc_sb.content_margin_top = 3; hc_sb.content_margin_bottom = 3
	_home_color_label.add_theme_stylebox_override("normal", hc_sb)
	_refresh_carousel()
	for k in _lobbies.keys():
		var lob: Control = _lobbies[k]
		if lob.has_method("sync_state"):
			lob.sync_state(_state)


# ---------------------------------------------------------------- Gaya Neon Futuristik
func _neon_box(bg: Color, radius: int, border: Color, bw: int, glow: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	if glow > 0.0:
		sb.shadow_color = Color(border.r, border.g, border.b, glow)
		sb.shadow_size = 12
	return sb

func _fx_btn(txt: String, bg: Color, fs: int, min_sz: Vector2, rim: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.14))
	b.add_theme_constant_override("outline_size", 5)
	_restyle_fx_btn(b, bg, rim)
	return b

func _restyle_fx_btn(b: Button, bg: Color, rim: Color) -> void:
	var n: StyleBoxFlat = _neon_box(bg, 14, rim, 2, 0.55)
	var h: StyleBoxFlat = _neon_box(bg.lightened(0.14), 14, rim.lightened(0.2), 3, 0.85)
	var p: StyleBoxFlat = _neon_box(bg.darkened(0.16), 14, rim, 2, 0.30)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)

func _grant_ad_reward(rw: int, src_label: String = "SPONSOR") -> void:
	var rc_ad: Node = get_node_or_null("/root/RankingClient")
	if rc_ad != null and rc_ad.has_method("add_vp"):
		rc_ad.call("add_vp", rw)
	_refresh_profile_header()
	if _hint != null:
		_hint.text = "🎁 +%d VP DARI %s!" % [rw, src_label]
		get_tree().create_timer(2.4).timeout.connect(func(): _apply_language())

func _on_admob_reward_earned(rw: int) -> void:
	_grant_ad_reward(rw, "IKLAN")

func _open_sponsor_ad() -> void:
	# Mode Hybrid: jika AdMob Rewarded siap di Android, tampilkan AdMob; jika tidak (Web/offline), tampilkan Sponsor Card mandiri
	var am: Node = get_node_or_null("/root/AdMobClient")
	if am != null and am.has_method("is_rewarded_ready") and bool(am.call("is_rewarded_ready")):
		if not am.is_connected("reward_earned", Callable(self, "_on_admob_reward_earned")):
			am.connect("reward_earned", Callable(self, "_on_admob_reward_earned"))
		if bool(am.call("show_rewarded")):
			return
	if _sponsor_modal == null:
		_sponsor_modal = SponsorAdModalScript.new()
		add_child(_sponsor_modal)
		_sponsor_modal.reward_claimed.connect(func(rw: int):
			_grant_ad_reward(rw, "SPONSOR")
		)
	else:
		_sponsor_modal.open_ad()
