extends RefCounted
# ToonKit.gd — Komponen UI "toon" cerah untuk sub-menu Lobi Ludo (mengikuti mockup baru):
#   ToonPanel   : panel biru bingkai emas + pita judul menimpa tepi atas
#   ToonStage   : panggung karakter bulat (gradien langit + sorot cahaya + bintang berkelip, via shader)
#   ToonPill    : pil berwarna (nama karakter, rarity)
#   ToonIconBtn : tombol/ikon bulat tanpa font (trophy, friends, exit, gear, plus, chevron)
#   btn / cta / dropdown / form_row / logo / round_tex_rect : pabrik widget
# Semua gambar digambar lewat StyleBox/shader/_draw — tidak butuh aset baru dan aman untuk Android (GL Compatibility).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TS = preload("res://scripts/ToonStyle.gd")

# Topeng kotak-bulat (avatar bulat, thumbnail map sudut bulat)
const MASK_SHADER: String = """
shader_type canvas_item;
uniform vec2 box_size = vec2(64.0, 64.0);
uniform float radius = 12.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * box_size;
	vec2 q = abs(p) - (box_size * 0.5 - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.6, d);
}
"""

# Latar panggung: gradien vertikal + sorot radial + cincin tepi, semuanya terpotong sudut bulat
const STAGE_SHADER: String = """
shader_type canvas_item;
uniform vec2 box_size = vec2(300.0, 220.0);
uniform float radius = 26.0;
uniform vec4 col_top : source_color = vec4(0.52, 0.82, 1.0, 1.0);
uniform vec4 col_bot : source_color = vec4(0.12, 0.36, 0.86, 1.0);
uniform vec4 col_glow : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float glow_amt = 0.50;
uniform vec4 rim_col : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float rim_w = 3.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * box_size;
	vec2 q = abs(p) - (box_size * 0.5 - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float mask = 1.0 - smoothstep(-1.0, 0.6, d);
	vec3 base = mix(col_top.rgb, col_bot.rgb, UV.y);
	vec2 g = (UV - vec2(0.5, 0.60)) * vec2(1.0, 1.25);
	float gl = exp(-dot(g, g) * 6.5) * glow_amt;
	vec3 col = base + col_glow.rgb * gl;
	float rim = smoothstep(-rim_w - 1.0, -rim_w, d);
	col = mix(col, rim_col.rgb, rim * 0.9);
	COLOR = vec4(col, mask);
}
"""

static var _mask_shader: Shader = null
static var _dice_tex: ImageTexture = null

# ---------------------------------------------------------------- PANEL + PITA JUDUL
class ToonPanel extends VBoxContainer:
	var title_label: Label = null
	var body: VBoxContainer = null

	func _init(title_txt: String, extras: Array = []) -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("separation", -20)

		var rib := PanelContainer.new()
		rib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rib.z_index = 2
		rib.add_theme_stylebox_override("panel", TS.with_margins(TS.sbox(TS.PANEL_DEEP, 18, TS.GOLD, 3, 5, 6), 22.0, 4.0, 22.0, 7.0))
		add_child(rib)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		rib.add_child(row)
		row.add_child(_star())
		title_label = UiTheme.label(title_txt, 21, Color(1, 1, 1), 7)
		row.add_child(title_label)
		row.add_child(_star())
		for e in extras:
			row.add_child(e)

		var outer := PanelContainer.new()
		outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		outer.add_theme_stylebox_override("panel", TS.sbox(TS.PANEL_BLUE, 30, TS.GOLD, 5, 6, 12))
		add_child(outer)

		var inner := PanelContainer.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var in_sb: StyleBoxFlat = TS.sbox(Color(0.24, 0.56, 1.0, 0.24), 24, Color(0.66, 0.88, 1.0, 0.65), 2, 2)
		in_sb.border_width_top = 3
		inner.add_theme_stylebox_override("panel", in_sb)
		outer.add_child(inner)

		var mc := MarginContainer.new()
		mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mc.add_theme_constant_override("margin_left", 14)
		mc.add_theme_constant_override("margin_right", 14)
		mc.add_theme_constant_override("margin_top", 32)
		mc.add_theme_constant_override("margin_bottom", 14)
		inner.add_child(mc)

		body = VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 12)
		mc.add_child(body)

	class SparkleDot extends Control:
		func _init() -> void:
			custom_minimum_size = Vector2(16, 16)
			size_flags_vertical = Control.SIZE_SHRINK_CENTER
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		func _draw() -> void:
			var c: Vector2 = size * 0.5
			var r: float = minf(size.x, size.y) * 0.46
			var ri: float = r * 0.36
			var pts := PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(ri, -ri),
				c + Vector2(r, 0),  c + Vector2(ri, ri),
				c + Vector2(0, r),  c + Vector2(-ri, ri),
				c + Vector2(-r, 0), c + Vector2(-ri, -ri),
			])
			draw_colored_polygon(pts, TS.GOLD)
			draw_circle(c, ri * 0.55, Color(1.0, 0.98, 0.82))

	func _star() -> Control:
		return SparkleDot.new()

# ---------------------------------------------------------------- PANGGUNG KARAKTER
class StageFx extends Control:
	const SPARKS: Array = [
		Vector3(0.16, 0.20, 0.0),
		Vector3(0.84, 0.28, 1.7),
		Vector3(0.28, 0.72, 3.1),
		Vector3(0.78, 0.64, 4.4),
		Vector3(0.52, 0.10, 5.6),
	]
	var _t: float = 0.0

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for sp in SPARKS:
			var v: Vector3 = sp
			var tw: float = 0.5 + 0.5 * sin(_t * 2.2 + v.z)
			var c := Vector2(size.x * v.x, size.y * v.y)
			var r: float = 5.0 + 5.0 * tw
			var col := Color(1, 1, 1, 0.25 + 0.60 * tw)
			draw_line(c + Vector2(-r, 0.0), c + Vector2(r, 0.0), col, 2.0, true)
			draw_line(c + Vector2(0.0, -r), c + Vector2(0.0, r), col, 2.0, true)
			draw_circle(c, 2.0, col)

class ToonStage extends Control:
	var _bg: ColorRect = null
	var _mat: ShaderMaterial = null
	var _fx: Control = null

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		_bg = ColorRect.new()
		_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = STAGE_SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_bg.material = _mat
		add_child(_bg)
		_fx = StageFx.new()
		add_child(_fx)
		resized.connect(_on_resized)

	func _on_resized() -> void:
		_mat.set_shader_parameter("box_size", size)

	# Nama sama dengan HexMediaFrame lama supaya logika LudoLobby tidak perlu berubah
	func set_frame_color(col: Color, _alpha: float = 0.5) -> void:
		_mat.set_shader_parameter("rim_col", col.lightened(0.35))

	# Konten (SubViewport 3D) selalu di bawah lapisan bintang
	func add_content(n: Node) -> void:
		add_child(n)
		move_child(_fx, -1)

# ---------------------------------------------------------------- PIL BERWARNA
class ToonPill extends PanelContainer:
	var label: Label = null

	func _init(txt: String, bg: Color, fg: Color = Color(1, 1, 1), fs: int = 14) -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		label = UiTheme.label(txt, fs, fg, 4)
		add_child(label)
		set_colors(bg, fg)

	func set_colors(bg: Color, fg: Color) -> void:
		add_theme_stylebox_override("panel", TS.with_margins(TS.sbox(bg, 16, bg.darkened(0.40), 2, 4, 3), 14.0, 3.0, 14.0, 5.0))
		label.add_theme_color_override("font_color", fg)
		if fg.r < 0.5:
			label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.35))
		else:
			label.add_theme_color_override("font_outline_color", bg.darkened(0.55))

# ---------------------------------------------------------------- TOMBOL IKON BULAT (digambar, tanpa font)
class ToonIconBtn extends Button:
	var kind: String = "trophy"
	var base: Color = Color(0.10, 0.30, 0.80)
	var flat_mode: bool = false
	var glyph_col: Color = Color(1, 1, 1)

	func _init(k: String, sz: float = 52.0, base_col: Color = Color(0.10, 0.30, 0.80), is_flat: bool = false) -> void:
		kind = k
		base = base_col
		flat_mode = is_flat
		text = ""
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(sz, sz)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		if flat_mode:
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		mouse_entered.connect(func(): queue_redraw())
		mouse_exited.connect(func(): queue_redraw())
		button_down.connect(func(): queue_redraw())
		button_up.connect(func(): queue_redraw())

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var u: float = minf(size.x, size.y) / 52.0
		if not flat_mode:
			var fill: Color = base
			if disabled:
				fill = Color(0.42, 0.50, 0.66)
			elif is_pressed():
				fill = base.darkened(0.15)
			elif is_hovered():
				fill = base.lightened(0.14)
			draw_circle(c + Vector2(0.0, 2.5 * u), 24.0 * u, Color(0.0, 0.05, 0.25, 0.35))
			draw_circle(c, 24.0 * u, Color(1, 1, 1))
			draw_circle(c, 21.0 * u, fill)
			draw_arc(c + Vector2(0.0, -2.0 * u), 16.0 * u, PI * 1.15, PI * 1.85, 14, Color(1, 1, 1, 0.28), 3.0 * u, true)
		_draw_glyph(c, u)

	func _draw_glyph(c: Vector2, u: float) -> void:
		var w: Color = glyph_col
		if kind == "trophy":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-10, -14) * u, c + Vector2(10, -14) * u, c + Vector2(8, -2) * u,
				c + Vector2(3, 3) * u, c + Vector2(-3, 3) * u, c + Vector2(-8, -2) * u,
			]), w)
			draw_arc(c + Vector2(-11, -9) * u, 5.0 * u, PI * 0.5, PI * 1.5, 12, w, 2.6 * u, true)
			draw_arc(c + Vector2(11, -9) * u, 5.0 * u, -PI * 0.5, PI * 0.5, 12, w, 2.6 * u, true)
			draw_rect(Rect2(c + Vector2(-2, 3) * u, Vector2(4, 6) * u), w)
			draw_rect(Rect2(c + Vector2(-8, 9) * u, Vector2(16, 4) * u), w)
		elif kind == "friends":
			_person(c + Vector2(8, 0) * u, u * 0.86, Color(w.r, w.g, w.b, 0.62))
			_person(c + Vector2(-7, 1) * u, u, w)
		elif kind == "exit":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-13, 0) * u, c + Vector2(-1, -11) * u, c + Vector2(-1, -5) * u,
				c + Vector2(12, -5) * u, c + Vector2(12, 5) * u, c + Vector2(-1, 5) * u,
				c + Vector2(-1, 11) * u,
			]), w)
		elif kind == "gear":
			draw_arc(c, 8.5 * u, 0.0, TAU, 28, w, 4.0 * u, true)
			for i in range(8):
				var a: float = TAU * float(i) / 8.0
				var dir := Vector2(cos(a), sin(a))
				draw_line(c + dir * 11.0 * u, c + dir * 15.5 * u, w, 4.4 * u, true)
			draw_circle(c, 3.0 * u, w)
		elif kind == "plus":
			draw_rect(Rect2(c + Vector2(-9, -2.6) * u, Vector2(18, 5.2) * u), w)
			draw_rect(Rect2(c + Vector2(-2.6, -9) * u, Vector2(5.2, 18) * u), w)
		elif kind == "chevron_l":
			draw_polyline(PackedVector2Array([c + Vector2(4, -11) * u, c + Vector2(-5, 0) * u, c + Vector2(4, 11) * u]), w, 5.0 * u, true)
		elif kind == "chevron_r":
			draw_polyline(PackedVector2Array([c + Vector2(-4, -11) * u, c + Vector2(5, 0) * u, c + Vector2(-4, 11) * u]), w, 5.0 * u, true)

	func _person(at: Vector2, u: float, col: Color) -> void:
		draw_circle(at + Vector2(0, -8) * u, 5.4 * u, col)
		var pts := PackedVector2Array()
		for i in range(13):
			var a: float = PI + PI * float(i) / 12.0
			pts.append(at + Vector2(cos(a) * 9.5, 13.0 + sin(a) * 10.0) * u)
		draw_colored_polygon(pts, col)

# ---------------------------------------------------------------- MAHKOTA LOGO
class CrownArt extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(56, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var pts := PackedVector2Array([
			Vector2(w * 0.12, h * 0.96), Vector2(w * 0.04, h * 0.24), Vector2(w * 0.30, h * 0.56),
			Vector2(w * 0.50, h * 0.02), Vector2(w * 0.70, h * 0.56), Vector2(w * 0.96, h * 0.24),
			Vector2(w * 0.88, h * 0.96),
		])
		draw_colored_polygon(pts, TS.GOLD)
		var ln := pts.duplicate()
		ln.append(pts[0])
		draw_polyline(ln, TS.GOLD_DK, 2.0, true)
		draw_circle(Vector2(w * 0.50, h * 0.66), 3.4, Color(0.92, 0.20, 0.30))
		draw_circle(Vector2(w * 0.28, h * 0.78), 2.6, Color(0.20, 0.60, 1.0))
		draw_circle(Vector2(w * 0.72, h * 0.78), 2.6, Color(0.30, 0.86, 0.40))

# ================================================================= PABRIK WIDGET
static func rounded_material(box: Vector2, radius: float) -> ShaderMaterial:
	if _mask_shader == null:
		_mask_shader = Shader.new()
		_mask_shader.code = MASK_SHADER
	var m := ShaderMaterial.new()
	m.shader = _mask_shader
	m.set_shader_parameter("box_size", box)
	m.set_shader_parameter("radius", radius)
	return m

# Gambar dengan sudut bulat (radius = setengah sisi pendek -> bulat penuh, cocok untuk avatar)
static func round_tex_rect(tex: Texture2D, box: Vector2, radius: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = box
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = rounded_material(box, radius)
	tr.material = mat
	tr.resized.connect(func(): mat.set_shader_parameter("box_size", tr.size))
	return tr

# Ikon dadu putih (dibuat sekali, dipakai di tombol MULAI & logo)
static func dice_texture() -> Texture2D:
	if _dice_tex != null:
		return _dice_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half: float = float(sz) * 0.5
	var rad: float = float(sz) * 0.22
	var inset: float = 3.0
	var edge := Color(0.62, 0.72, 0.92, 1.0)
	for y in range(sz):
		for x in range(sz):
			var qx: float = absf(float(x) + 0.5 - half) - (half - inset - rad)
			var qy: float = absf(float(y) + 0.5 - half) - (half - inset - rad)
			var d: float = Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - rad
			if d < -2.5:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif d < 0.0:
				img.set_pixel(x, y, edge)
			elif d < 1.0:
				img.set_pixel(x, y, Color(edge.r, edge.g, edge.b, 1.0 - d))
	var pips: Array = [Vector2(0.30, 0.30), Vector2(0.70, 0.30), Vector2(0.50, 0.50), Vector2(0.30, 0.70), Vector2(0.70, 0.70)]
	var pr: float = float(sz) * 0.085
	var pip_col := Color(0.10, 0.16, 0.50, 1.0)
	for pv in pips:
		var pc: Vector2 = (pv as Vector2) * float(sz)
		for y in range(int(pc.y - pr - 1.0), int(pc.y + pr + 2.0)):
			for x in range(int(pc.x - pr - 1.0), int(pc.x + pr + 2.0)):
				var dd: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(pc)
				if dd <= pr:
					img.set_pixel(x, y, pip_col)
	_dice_tex = ImageTexture.create_from_image(img)
	return _dice_tex

static func btn(txt: String, kind: String, fs: int = 20, min_size: Vector2 = Vector2(0, 48)) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	var base: Color = TS.kind_color(kind)
	TS.style_button(b, base, fs, 18, TS.contrast_text(base) if kind == "gold" else Color(1, 1, 1))
	return b

# Tombol utama besar (emas) dengan ikon dadu
static func cta(txt: String, min_h: float = 66.0, fs: int = 30) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, min_h)
	TS.style_button(b, TS.kind_color("gold"), fs, 26, Color(1, 1, 1), Color(0.50, 0.24, 0.02), 24.0)
	b.icon = dice_texture()
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", int(min_h * 0.62))
	b.add_theme_constant_override("h_separation", 14)
	return b

# Dropdown bulat biru. items: [[id:int, teks:String], ...]
static func dropdown(items: Array, fs: int = 20) -> OptionButton:
	var ob := OptionButton.new()
	ob.focus_mode = Control.FOCUS_NONE
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ob.custom_minimum_size = Vector2(0, 48)
	ob.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ob.fit_to_longest_item = false
	TS.style_button(ob, Color(0.16, 0.50, 0.98), fs, 20, Color(1, 1, 1), Color(0.04, 0.20, 0.62), 40.0)
	ob.add_theme_constant_override("arrow_margin", 14)
	var pm: PopupMenu = ob.get_popup()
	pm.add_theme_stylebox_override("panel", TS.with_margins(TS.sbox(Color(0.07, 0.24, 0.66), 18, TS.GOLD, 3, 3, 8), 8.0, 8.0, 8.0, 8.0))
	pm.add_theme_stylebox_override("hover", TS.sbox(Color(0.22, 0.58, 1.0), 12, Color(1, 1, 1, 0), 0))
	pm.add_theme_font_size_override("font_size", fs)
	pm.add_theme_constant_override("v_separation", 14)
	for cn in ["font_color", "font_hover_color", "font_accelerator_color"]:
		pm.add_theme_color_override(cn, Color(1, 1, 1))
	for it in items:
		var arr: Array = it
		ob.add_item(String(arr[1]), int(arr[0]))
	return ob

static func select_id(ob: OptionButton, id: int) -> void:
	if ob == null:
		return
	var idx: int = ob.get_item_index(id)
	if idx >= 0 and ob.selected != idx:
		ob.select(idx)

# Baris form: ikon + label + kontrol
static func form_row(icon_kind: String, label_txt: String, field: Control) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	var ic := ToonIconBtn.new(icon_kind, 40.0, Color(0, 0, 0, 0), true)
	ic.glyph_col = TS.TEXT_SOFT
	row.add_child(ic)
	var l := UiTheme.label(label_txt, 19, Color(1, 1, 1), 5)
	l.custom_minimum_size = Vector2(96, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	row.add_child(field)
	return row

# Tombol warna pion: berwarna sesuai tim, terpilih = bingkai putih tebal
static func style_team_btn(b: Button, idx: int, selected: bool, txt: String) -> void:
	var base: Color = TS.team_btn_color(idx)
	TS.style_button(b, base, 17, 18, TS.contrast_text(base), Color(-1, -1, -1), 10.0)
	b.text = txt
	if selected:
		var sb: StyleBoxFlat = TS.btn_box(base, 18, false, 10.0)
		sb.border_color = Color(1, 1, 1)
		sb.set_border_width_all(4)
		sb.border_width_bottom = 8
		sb.shadow_color = Color(1, 1, 1, 0.50)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2.ZERO
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb)

static func _logo_dice(rot: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = dice_texture()
	tr.custom_minimum_size = Vector2(40, 40)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.pivot_offset = Vector2(20, 20)
	tr.rotation_degrees = rot
	return tr

# Logo "LUDO 3D": mahkota emas + huruf oranye tebal + dua dadu miring
static func logo(fs: int = 42) -> Control:
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_logo_dice(-14.0))
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", -6)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mid)
	var cr := CrownArt.new()
	cr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(cr)
	var lb := UiTheme.label("LUDO 3D", fs, Color(1.0, 0.70, 0.10), 14)
	lb.add_theme_color_override("font_outline_color", Color(0.10, 0.24, 0.66))
	lb.add_theme_color_override("font_shadow_color", Color(0.02, 0.08, 0.30, 0.55))
	lb.add_theme_constant_override("shadow_offset_y", 4)
	var fv := FontVariation.new()
	fv.base_font = lb.get_theme_default_font()
	fv.variation_embolden = 0.8
	lb.add_theme_font_override("font", fv)
	mid.add_child(lb)
	hb.add_child(_logo_dice(14.0))
	return hb

# ================================================================= TAMBAHAN UNTUK SHOP & HALAMAN LAIN
const LobbyKit = preload("res://scripts/LobbyKit.gd")

# Pil dompet (ikon koin/permata + teks). Mengembalikan [panel, label]
static func wallet_pill(kind: String, fs: int = 17) -> Array:
	var pc := PanelContainer.new()
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.add_theme_stylebox_override("panel", TS.with_margins(TS.sbox(Color(0.07, 0.22, 0.62, 0.96), 26, Color(0.04, 0.14, 0.44), 3, 4, 5), 8.0, 4.0, 16.0, 6.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	pc.add_child(hb)
	var ic := LobbyKit.HudIcon.new(kind)
	ic.custom_minimum_size = Vector2(26, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var lb := UiTheme.label("", fs, Color(1, 1, 1), 5)
	hb.add_child(lb)
	return [pc, lb]

# Plakat judul halaman (biru tua bingkai emas)
static func title_plate(txt: String, fs: int = 26) -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.add_theme_stylebox_override("panel", TS.with_margins(TS.sbox(TS.PANEL_DEEP, 26, TS.GOLD, 4, 8, 10), 34.0, 5.0, 34.0, 10.0))
	var lb := UiTheme.label(txt, fs, Color(1.0, 0.86, 0.30), 8)
	lb.add_theme_color_override("font_outline_color", Color(0.04, 0.12, 0.42))
	var fv := FontVariation.new()
	fv.base_font = lb.get_theme_default_font()
	fv.variation_embolden = 0.6
	lb.add_theme_font_override("font", fv)
	pc.add_child(lb)
	return pc

static func _mark_selected(b: Button, base: Color, pad_h: float) -> void:
	var sb: StyleBoxFlat = TS.btn_box(base, 18, false, pad_h)
	sb.border_color = Color(1, 1, 1)
	sb.set_border_width_all(4)
	sb.border_width_bottom = 8
	sb.shadow_color = Color(1, 1, 1, 0.45)
	sb.shadow_size = 9
	sb.shadow_offset = Vector2.ZERO
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)

# Tab/segmen: terpilih = berwarna + bingkai putih, tidak terpilih = biru redup
static func style_tab(b: Button, col: Color, selected: bool, fs: int = 16) -> void:
	var base: Color = col if selected else Color(0.14, 0.38, 0.82)
	var txt_col: Color = TS.contrast_text(base) if selected else Color(0.88, 0.94, 1.0)
	var ol: Color = base.lightened(0.45) if txt_col.r < 0.5 else Color(-1, -1, -1)
	TS.style_button(b, base, fs, 18, txt_col, ol, 10.0)
	if selected:
		_mark_selected(b, base, 10.0)

# Tombol status "selesai" (hijau, tidak bisa ditekan tapi tetap berwarna)
static func done_btn(txt: String, fs: int = 15, min_size: Vector2 = Vector2(0, 46)) -> Button:
	var b: Button = btn(txt, "green", fs, min_size)
	b.add_theme_stylebox_override("disabled", TS.btn_box(TS.kind_color("green"), 18, false))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1))
	b.disabled = true
	return b

# Animasi spring pop-in mulus untuk semua pop-up/modal
static func animate_pop_in(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.modulate.a = 0.0
	ctrl.scale = Vector2(0.86, 0.86)
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := ctrl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ctrl.resized.connect(func():
		if is_instance_valid(ctrl):
			ctrl.pivot_offset = ctrl.size * 0.5
	, CONNECT_ONE_SHOT)

# Efek partikel koin/bintang 3D PNG melayang menuju pojok kanan atas saat klaim hadiah
static func spawn_reward_burst(host: Control, origin: Vector2, icon_path: String = "res://assets/ui/toon/icon_bp_coins.png", count: int = 8) -> void:
	if host == null or not is_instance_valid(host) or not ResourceLoader.exists(icon_path):
		return
	var tex: Texture2D = load(icon_path) as Texture2D
	if tex == null:
		return
	var vp_sz: Vector2 = host.size if host.size.x > 64.0 else host.get_viewport_rect().size
	var target: Vector2 = Vector2(vp_sz.x - 180.0, 34.0)
	var start_pt: Vector2 = origin if origin.length() > 10.0 else (vp_sz * 0.5)
	for i in range(count):
		var sp := TextureRect.new()
		sp.texture = tex
		sp.custom_minimum_size = Vector2(32, 32)
		sp.size = Vector2(32, 32)
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.z_index = 90
		sp.position = start_pt - Vector2(16, 16)
		sp.scale = Vector2(0.4, 0.4)
		sp.pivot_offset = Vector2(16, 16)
		host.add_child(sp)
		var ang: float = TAU * float(i) / float(maxi(1, count)) + float(i % 3) * 0.25
		var spread: Vector2 = start_pt + Vector2(cos(ang), sin(ang)) * (56.0 + float(i % 3) * 18.0) - Vector2(16, 16)
		var delay: float = float(i) * 0.035
		var tw := sp.create_tween()
		tw.tween_interval(delay)
		tw.set_parallel(true)
		tw.tween_property(sp, "position", spread, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "scale", Vector2(1.05, 1.05), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.set_parallel(false)
		tw.set_parallel(true)
		tw.tween_property(sp, "position", target, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(sp, "scale", Vector2(0.45, 0.45), 0.42)
		tw.tween_property(sp, "modulate:a", 0.0, 0.42).set_delay(0.18)
		tw.set_parallel(false)
		tw.tween_callback(sp.queue_free)
