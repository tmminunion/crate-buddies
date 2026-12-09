extends RefCounted
# ToonSkin.gd — Kulit gambar (assets/ui/toon, dipotong dari desain) untuk sub-menu Lobi Ludo.
# Bila aset tidak ada, tampilan ToonKit bawaan tetap dipakai.

const DIR: String = "res://assets/ui/toon/"

static func tex(n: String) -> Texture2D:
	var p: String = DIR + n + (".jpg" if n == "bg" else ".png")
	if not ResourceLoader.exists(p):
		return null
	return load(p) as Texture2D

static func box(n: String, ml: float, mt: float, mr: float, mb: float, pad_h: float = 12.0, tint: Color = Color(1, 1, 1)) -> StyleBoxTexture:
	var t: Texture2D = tex(n)
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = ml
	sb.texture_margin_top = mt
	sb.texture_margin_right = mr
	sb.texture_margin_bottom = mb
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 6.0
	sb.modulate_color = tint
	return sb

# Tombol 3-slice (kiri/kanan tetap, tengah melar)
static func button(b: Button, n: String, ml: float, mr: float, pad_h: float = 14.0) -> void:
	var normal: StyleBoxTexture = box(n, ml, 0.0, mr, 0.0, pad_h)
	if normal == null:
		return
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", box(n, ml, 0.0, mr, 0.0, pad_h, Color(1.08, 1.08, 1.08)))
	b.add_theme_stylebox_override("pressed", box(n, ml, 0.0, mr, 0.0, pad_h, Color(0.86, 0.86, 0.86)))
	b.add_theme_stylebox_override("disabled", box(n, ml, 0.0, mr, 0.0, pad_h, Color(0.62, 0.64, 0.70)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

static func team_button(b: Button, idx: int, selected: bool) -> void:
	var n: String = "team_" + String(["blue", "red", "yellow", "green"][clampi(idx, 0, 3)])
	button(b, n, 12.0, 11.0, 8.0)
	if not selected:
		var dim: StyleBoxTexture = box(n, 12.0, 0.0, 11.0, 0.0, 8.0, Color(0.74, 0.76, 0.82))
		if dim != null:
			b.add_theme_stylebox_override("normal", dim)

# Tombol ikon bergambar menggantikan gambar _draw ToonIconBtn
static func icon_button(n: String, sz: Vector2) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button(b, n, 0.0, 0.0, 0.0)
	return b

static func panel(p: Control) -> void:
	# ToonPanel: anak 0 = pita judul, anak 1 = bingkai luar, di dalamnya lapisan dalam
	var ribbon_sb: StyleBoxTexture = box("ribbon", 30.0, 0.0, 30.0, 0.0, 28.0)
	var frame_sb: StyleBoxTexture = box("panel", 36.0, 36.0, 36.0, 36.0, 0.0)
	if ribbon_sb == null or frame_sb == null:
		return
	var rib := p.get_child(0) as PanelContainer
	rib.custom_minimum_size = Vector2(0, 46)
	rib.add_theme_stylebox_override("panel", ribbon_sb)
	var outer := p.get_child(1) as PanelContainer
	outer.add_theme_stylebox_override("panel", frame_sb)
	(outer.get_child(0) as PanelContainer).add_theme_stylebox_override("panel", StyleBoxEmpty.new())

static func logo(h: float) -> Control:
	var tr := TextureRect.new()
	var t: Texture2D = tex("logo")
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ratio: float = 3.05
	if t != null and t.get_height() > 0:
		ratio = float(t.get_width()) / float(t.get_height())
	tr.custom_minimum_size = Vector2(h * ratio, h)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr
