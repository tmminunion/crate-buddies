extends RefCounted
# UiTheme.gd — Tema Modern Futuristik Cyberpunk Neon bersama untuk Main Menu dan seluruh 15 Sub-Lobi Mode.
# Mengubah 1 file ini otomatis memperbarui gaya panel, kartu, tombol, swatch, segmen, dan potret di semua mode.

const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

const PORTRAITS: Array = [
	preload("res://assets/portraits/buddy_0.png"),
	preload("res://assets/portraits/buddy_1.png"),
	preload("res://assets/portraits/buddy_2.png"),
	preload("res://assets/portraits/buddy_3.png"),
]

static func get_portraits() -> Array:
	return PORTRAITS

const MAP_THUMBS: Dictionary = {
	"island": preload("res://assets/maps/island.jpg"),
	"canyon": preload("res://assets/maps/canyon.jpg"),
	"factory": preload("res://assets/maps/factory.jpg"),
	"arctic": preload("res://assets/maps/arctic.jpg"),
}

# Palet Cyberpunk Esports Modern (kaca gelap transparan + neon cyan & emas)
const COL_OUTLINE := Color(0.14, 0.84, 1.0, 0.88)
const COL_PANEL := Color(0.025, 0.065, 0.165, 0.74)
const COL_CARD := Color(0.04, 0.11, 0.25, 0.82)
const COL_CARD_ON := Color(0.07, 0.24, 0.48, 0.94)
const COL_CARD_LOCK := Color(0.04, 0.07, 0.14, 0.88)
const COL_TEXT := Color(0.98, 0.99, 1.0)
const COL_MUTED := Color(0.62, 0.82, 0.98)
const COL_GOLD := Color(1.0, 0.80, 0.16)
const COL_ORANGE := Color(1.0, 0.52, 0.12)
const COL_CYAN := Color(0.18, 0.88, 1.0)
const COL_GREEN := Color(0.14, 0.86, 0.46)

const DIFF_KEYS: Array = ["easy", "normal", "hard"]
const DIFFS: Dictionary = {
	"easy": {"name": "Easy", "col": Color(0.14, 0.82, 0.46)},
	"normal": {"name": "Normal", "col": Color(1.0, 0.68, 0.12)},
	"hard": {"name": "Hard", "col": Color(0.96, 0.24, 0.32)},
}


# Potret karakter dengan platform cincin holografis cyan di bawah kaki & mahkota emas untuk pemimpin (KAMU)
class BuddyPortrait extends Control:
	var _tex: TextureRect
	var _bob: bool = false
	var _t: float = 0.0

	func _init(w: int = 112, h: int = 136, do_bob: bool = false, flip_right: bool = false) -> void:
		custom_minimum_size = Vector2(w, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bob = do_bob

		_tex = TextureRect.new()
		_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tex.offset_top = 14.0 if do_bob else 4.0
		_tex.offset_bottom = -12.0
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_tex.flip_h = flip_right
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex.texture = PORTRAITS[0]
		add_child(_tex)
		set_process(do_bob)

	func set_team_color_idx(idx: int) -> void:
		var ci := clampi(idx, 0, PORTRAITS.size() - 1)
		_tex.texture = PORTRAITS[ci]

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		_tex.position.y = (14.0 if _bob else 4.0) + sin(_t * 2.6) * 3.5
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var py: float = size.y - 12.0
		# Platform lingkaran holografis neon cyan di bawah kaki
		var ring_col := Color(1.0, 0.82, 0.20, 0.85) if _bob else Color(0.18, 0.88, 1.0, 0.72)
		var ring_fill := Color(1.0, 0.78, 0.16, 0.18) if _bob else Color(0.16, 0.78, 1.0, 0.16)
		var rx: float = minf(42.0, size.x * 0.42)
		var ry: float = 9.0
		var pts := PackedVector2Array()
		for i in range(24):
			var a: float = TAU * float(i) / 24.0
			pts.append(Vector2(cx + cos(a) * rx, py + sin(a) * ry))
		draw_colored_polygon(pts, ring_fill)
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, ring_col, 2.2, true)
		# Mahkota emas menyala di atas karakter utama (YOU)
		if _bob:
			var cy: float = 11.0 + sin(_t * 3.0) * 1.5
			var crown := PackedVector2Array([
				Vector2(cx - 12.0, cy + 7.0),
				Vector2(cx - 15.0, cy - 3.0),
				Vector2(cx - 5.0, cy + 2.0),
				Vector2(cx, cy - 8.0),
				Vector2(cx + 5.0, cy + 2.0),
				Vector2(cx + 15.0, cy - 3.0),
				Vector2(cx + 12.0, cy + 7.0),
			])
			draw_colored_polygon(crown, Color(1.0, 0.82, 0.16))
			draw_polyline(PackedVector2Array([crown[0], crown[1], crown[2], crown[3], crown[4], crown[5], crown[6], crown[0]]), Color(1.0, 0.96, 0.65), 1.4, true)


# Panel kaca futuristik neon (menggantikan gaya comic flat di semua 15 lobi sekaligus!)
static func comic_box(bg: Color, radius: int, border: Color = COL_OUTLINE, bw: int = 3, bottom_bw: int = 4, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	var eff_border: Color = border if border.a > 0.1 else COL_OUTLINE
	sb.border_color = eff_border
	var b_w: int = clampi(bw, 1, 4)
	sb.border_width_left = b_w
	sb.border_width_top = b_w
	sb.border_width_right = b_w
	sb.border_width_bottom = clampi(bottom_bw, b_w, 5)
	# Outer neon glow mengikuti warna bingkai
	sb.shadow_color = Color(eff_border.r, eff_border.g, eff_border.b, 0.38 if eff_border != COL_OUTLINE else 0.28)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 2)
	if margin > 0:
		sb.set_content_margin_all(margin)
	return sb

static func label(txt: String, fs: int, col: Color, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10, 0.95))
		l.add_theme_constant_override("outline_size", outline)
	return l

static func btn(txt: String, col: Color, fs: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10, 0.95))
	b.add_theme_constant_override("outline_size", 5)

	if min_size.y >= 64.0 and ResourceLoader.exists("res://assets/ui/btn_start.png"):
		var tex := load("res://assets/ui/btn_start.png") as Texture2D
		var sbt := StyleBoxTexture.new()
		sbt.texture = tex
		sbt.content_margin_top = 8.0
		sbt.content_margin_bottom = 8.0
		sbt.content_margin_left = 24.0
		sbt.content_margin_right = 24.0
		var hovt := sbt.duplicate() as StyleBoxTexture
		hovt.modulate_color = Color(1.14, 1.14, 1.14, 1.0)
		var prst := sbt.duplicate() as StyleBoxTexture
		prst.modulate_color = Color(0.86, 0.86, 0.86, 1.0)
		b.add_theme_stylebox_override("normal", sbt)
		b.add_theme_stylebox_override("hover", hovt)
		b.add_theme_stylebox_override("pressed", prst)
		return b

	var rim: Color = col.lightened(0.42)
	var sb := comic_box(col, 14, rim, 2, 4)
	sb.shadow_color = Color(col.r, col.g, col.b, 0.55)
	sb.shadow_size = 14
	sb.content_margin_bottom = 3
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.14)
	hov.shadow_size = 18
	var prs := comic_box(col.darkened(0.12), 14, rim, 2, 2)
	prs.content_margin_top = 3
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	return b

static func pill(txt: String, bg: Color, fg: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", fg)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10, 0.92))
	l.add_theme_constant_override("outline_size", 3 if fg.v > 0.7 else 0)
	var sb := comic_box(bg, 12, bg.lightened(0.38), 2, 2)
	sb.shadow_size = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	l.add_theme_stylebox_override("normal", sb)
	return l

static func make_tap(ctrl: Control, cb: Callable) -> void:
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctrl.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			cb.call()
	)

static func ignore_mouse(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		ignore_mouse(c)

static func style_segment(b: Button, selected: bool, col: Color) -> void:
	var sb: StyleBoxFlat
	if selected:
		sb = comic_box(col, 10, col.lightened(0.50), 2, 3)
		sb.shadow_color = Color(col.r, col.g, col.b, 0.68)
		sb.shadow_size = 12
	else:
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.08, 0.19, 0.68)
		sb.border_color = Color(0.14, 0.76, 1.0, 0.32)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(10)
	var hov := sb.duplicate() as StyleBoxFlat
	if not selected:
		hov.bg_color = Color(0.10, 0.18, 0.34, 0.90)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var fc := Color(1, 1, 1) if selected else COL_MUTED
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10))
	b.add_theme_constant_override("outline_size", 4 if selected else 0)

static func _team_idx_from_color(col: Color) -> int:
	var best_i: int = 0
	var best_d: float = 99.0
	for i in range(TeamColors.NAMES.size()):
		var mc: Color = TeamColors.palette(i)["main"]
		var d: float = absf(mc.r - col.r) + absf(mc.g - col.g) + absf(mc.b - col.b)
		if d < best_d:
			best_d = d
			best_i = i
	return best_i

# Area gambar tombol tim yang benar-benar terisi (sisanya transparan) -> dipotong agar teks tepat di tengah
static func team_btn_region(tidx: int) -> Rect2:
	match tidx:
		0: return Rect2(1, 1, 389, 121)
		1: return Rect2(2, 3, 397, 123)
		2: return Rect2(2, 2, 384, 103)
		_: return Rect2(1, 1, 377, 111)

static func style_swatch(b: Button, col: Color, selected: bool, label_txt: String = "") -> void:
	var tidx: int = _team_idx_from_color(col)
	var tpath: String = "res://assets/ui/btn_team_%d.png" % tidx
	if ResourceLoader.exists(tpath):
		var sbt := StyleBoxTexture.new()
		sbt.texture = load(tpath) as Texture2D
		sbt.region_rect = team_btn_region(tidx)
		sbt.content_margin_left = 10.0
		sbt.content_margin_right = 10.0
		sbt.content_margin_top = 4.0
		sbt.content_margin_bottom = 4.0
		sbt.modulate_color = Color(1.16, 1.16, 1.16, 1.0) if selected else Color(0.68, 0.74, 0.84, 0.88)
		var hovt := sbt.duplicate() as StyleBoxTexture
		hovt.modulate_color = Color(1.22, 1.22, 1.22, 1.0)
		b.add_theme_stylebox_override("normal", sbt)
		b.add_theme_stylebox_override("hover", hovt)
		b.add_theme_stylebox_override("pressed", hovt)
	else:
		var border_col := Color(0.95, 0.98, 1.0) if selected else col.lightened(0.25)
		var bg_col := col if selected else Color(col.r * 0.48, col.g * 0.48, col.b * 0.48, 0.80)
		var radius: int = 12 if label_txt != "" else 20
		var sb := comic_box(bg_col, radius, border_col, 3 if selected else 2, 3 if selected else 2)
		sb.shadow_color = Color(col.r, col.g, col.b, 0.82 if selected else 0.24)
		sb.shadow_size = 16 if selected else 6
		var hov := sb.duplicate() as StyleBoxFlat
		hov.bg_color = col.lightened(0.16)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", hov)
	if label_txt != "":
		var short_nm: String = label_txt.split(" ")[0]
		b.text = ("⚑ " + short_nm) if selected else short_nm
		b.add_theme_font_size_override("font_size", 17 if selected else 16)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		b.text = "⚑" if selected else ""
		b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10))
	b.add_theme_constant_override("outline_size", 5)

static func make_map_card(key: String, on_select: Callable, thumb_h: float = 84.0, expand_v: bool = false) -> PanelContainer:
	var def: Dictionary = MapLoader.load_map(key)
	var menu_def: Dictionary = def["menu"]
	var info: Dictionary = {
		"name": String(menu_def["name"]), "desc": String(menu_def["desc"]),
		"sky": MapLoader.color(menu_def["sky"]), "ground": MapLoader.color(menu_def["ground"]),
	}
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var clip := PanelContainer.new()
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip.custom_minimum_size = Vector2(0, thumb_h)
	var clip_sb := StyleBoxFlat.new()
	clip_sb.bg_color = Color(1, 1, 1, 1)
	clip_sb.set_corner_radius_all(12)
	clip.add_theme_stylebox_override("panel", clip_sb)
	card.add_child(clip)

	var frame := Control.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip.add_child(frame)

	var thumb_tex: Texture2D = MAP_THUMBS.get(key, null)
	if thumb_tex == null:
		for ext in ["jpg", "png"]:
			var tpath: String = "res://assets/maps/%s.%s" % [key, ext]
			if ResourceLoader.exists(tpath):
				thumb_tex = load(tpath) as Texture2D
				break
	if thumb_tex != null:
		var pic := TextureRect.new()
		pic.texture = thumb_tex
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(pic)
	else:
		var bg := ColorRect.new()
		bg.color = info["sky"]
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.add_child(bg)

	# Pita cyber gelap di bawah foto map agar nama arena tajam terbaca
	var ribbon := PanelContainer.new()
	ribbon.anchor_left = 0.0
	ribbon.anchor_right = 1.0
	ribbon.anchor_top = 1.0
	ribbon.anchor_bottom = 1.0
	ribbon.offset_top = -38.0
	ribbon.offset_bottom = 0.0
	var rib_sb := StyleBoxFlat.new()
	rib_sb.bg_color = Color(0.02, 0.05, 0.14, 0.82)
	rib_sb.content_margin_left = 8
	rib_sb.content_margin_right = 8
	rib_sb.content_margin_top = 4
	rib_sb.content_margin_bottom = 4
	ribbon.add_theme_stylebox_override("panel", rib_sb)
	frame.add_child(ribbon)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 0)
	ribbon.add_child(tv)

	var title_l := label(String(info["name"]), 17 if expand_v else 15, COL_TEXT, 5)
	tv.add_child(title_l)

	ignore_mouse(card)
	make_tap(card, func(): on_select.call(key))
	return card

# ---------------------------------------------------------------- AESTHETIC MODE TITLE LOGO
static func make_mode_logo(mode_id: String, fallback_title: String, font_size: int = 30) -> Control:
	var lpath: String = "res://assets/sub/logo_%s.png" % mode_id
	if ResourceLoader.exists(lpath):
		var box := Control.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.custom_minimum_size = Vector2(380, 102)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tr := TextureRect.new()
		tr.texture = load(lpath) as Texture2D
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tr)
		return box
	var lbl := label(fallback_title, font_size, COL_GOLD, 9)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl

static var _dlc_map_thumbs: Dictionary = {}

static func clear_dlc_thumb_cache(key: String = "") -> void:
	if key == "":
		_dlc_map_thumbs.clear()
	else:
		_dlc_map_thumbs.erase(key)

static func _load_map_tex(key: String) -> Texture2D:
	if MAP_THUMBS.has(key) and MAP_THUMBS[key] != null:
		return MAP_THUMBS[key]
	if _dlc_map_thumbs.has(key) and _dlc_map_thumbs[key] != null:
		return _dlc_map_thumbs[key] as Texture2D
	for ext in ["jpg", "png"]:
		var p: String = "res://assets/maps/%s.%s" % [key, ext]
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	for sub in ["maps", "tracks", "stadiums"]:
		for dext in ["img", "png", "jpg", "webp"]:
			var dp: String = "user://dlc/%s/%s.%s" % [sub, key, dext]
			if FileAccess.file_exists(dp):
				var raw: PackedByteArray = FileAccess.get_file_as_bytes(dp)
				if raw.size() > 64:
					var img := Image.new()
					var ok: int = img.load_png_from_buffer(raw)
					if ok != OK:
						ok = img.load_jpg_from_buffer(raw)
					if ok != OK:
						ok = img.load_webp_from_buffer(raw)
					if ok == OK:
						var tex: ImageTexture = ImageTexture.create_from_image(img)
						_dlc_map_thumbs[key] = tex
						return tex
	return null


# ---------------------------------------------------------------- Reusable 3D Futuristic Hexagon-Bullet Button
class HexBulletButton extends Button:
	var bg_col: Color = Color(0.14, 0.72, 0.44)
	var rim_col: Color = Color(0.55, 1.0, 0.76)
	var selected_glow: bool = true
	var _lbl: Label = null

	func _init(txt: String = "MAIN ▶", bg: Color = Color(0.14, 0.72, 0.44), fs: int = 18, min_sz: Vector2 = Vector2(180, 50), rim: Color = Color(-1, -1, -1)) -> void:
		text = txt
		bg_col = bg
		rim_col = bg.lightened(0.45) if rim.r < 0.0 else rim
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = min_sz
		flat = true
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
		_lbl.add_theme_constant_override("outline_size", 5)
		_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
		_lbl.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func set_palette(bg: Color, rim: Color = Color(-1, -1, -1), is_sel: bool = true) -> void:
		bg_col = bg
		rim_col = bg.lightened(0.45) if rim.r < 0.0 else rim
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
		var ch_l: float = minf(body_h * 0.40, body_w * 0.18)
		var ch_r: float = minf(body_h * 0.46, body_w * 0.22)

		if selected_glow or hovered_now:
			var glow_a: float = 0.26 if hovered_now else 0.18
			var glow_poly := _hex_poly(pad_x - 2.5, y_off - 1.5, body_w + 5.0, body_h + depth + 3.0, ch_l + 2.0, ch_r + 2.0)
			draw_colored_polygon(glow_poly, Color(rim_col.r, rim_col.g, rim_col.b, glow_a))

		var base_poly := _hex_poly(pad_x, y_off + depth, body_w, body_h, ch_l, ch_r)
		draw_colored_polygon(base_poly, bg_col.darkened(0.58))
		var base_loop := base_poly.duplicate()
		base_loop.append(base_poly[0])
		draw_polyline(base_loop, rim_col.darkened(0.38), 1.8, true)

		var face_col: Color = bg_col.lightened(0.14) if hovered_now else (bg_col.darkened(0.10) if pressed_now else bg_col)
		var face_poly := _hex_poly(pad_x, y_off, body_w, body_h, ch_l, ch_r)
		draw_colored_polygon(face_poly, face_col)

		var mid_y: float = y_off + body_h * 0.46
		var top_gloss := PackedVector2Array([
			Vector2(pad_x + 3.0, mid_y),
			Vector2(pad_x + ch_l + 1.0, y_off + 2.0),
			Vector2(pad_x + body_w - ch_r - 1.0, y_off + 2.0),
			Vector2(pad_x + body_w - 3.0, mid_y),
		])
		draw_colored_polygon(top_gloss, Color(1.0, 1.0, 1.0, 0.25 if selected_glow else 0.14))

		var bot_y: float = y_off + body_h * 0.56
		var bot_shade := PackedVector2Array([
			Vector2(pad_x + 4.0, bot_y),
			Vector2(pad_x + body_w - 4.0, bot_y),
			Vector2(pad_x + body_w - ch_r - 1.0, y_off + body_h - 2.0),
			Vector2(pad_x + ch_l + 1.0, y_off + body_h - 2.0),
		])
		draw_colored_polygon(bot_shade, Color(0.0, 0.02, 0.08, 0.28))

		var inner_poly := _hex_poly(pad_x + 5.0, y_off + 4.0, body_w - 10.0, body_h - 8.0, maxf(4.0, ch_l - 3.0), maxf(4.0, ch_r - 3.0))
		var inner_loop := inner_poly.duplicate()
		inner_loop.append(inner_poly[0])
		draw_polyline(inner_loop, Color(1.0, 1.0, 1.0, 0.24 if selected_glow else 0.12), 1.2, true)

		var cy: float = y_off + body_h * 0.5
		var chev_col := Color(1.0, 1.0, 1.0, 0.55 if selected_glow else 0.28)
		draw_polyline(PackedVector2Array([
			Vector2(pad_x + 11.0, cy - 5.5),
			Vector2(pad_x + 16.5, cy),
			Vector2(pad_x + 11.0, cy + 5.5),
		]), chev_col, 1.8, true)
		draw_polyline(PackedVector2Array([
			Vector2(pad_x + body_w - 13.0, cy - 5.5),
			Vector2(pad_x + body_w - 7.5, cy),
			Vector2(pad_x + body_w - 13.0, cy + 5.5),
		]), chev_col, 1.8, true)

		draw_line(
			Vector2(pad_x + ch_l + 6.0, y_off + 2.5),
			Vector2(pad_x + body_w - ch_r - 6.0, y_off + 2.5),
			Color(1.0, 1.0, 1.0, 0.76 if selected_glow else 0.40),
			2.0,
			true
		)
		var rim_loop := face_poly.duplicate()
		rim_loop.append(face_poly[0])
		var rim_w: float = 2.6 if (selected_glow or hovered_now) else 1.8
		var draw_rim: Color = rim_col.lightened(0.18) if hovered_now else rim_col
		draw_polyline(rim_loop, draw_rim, rim_w, true)


class HexBannerBg extends Control:
	var bg_col: Color = Color(0.03, 0.07, 0.16, 0.72)
	var accent_col: Color = Color(1.0, 0.82, 0.22, 0.90)

	func _init(accent: Color = Color(1.0, 0.82, 0.22, 0.90), bg: Color = Color(0.03, 0.07, 0.16, 0.72)) -> void:
		accent_col = accent
		bg_col = bg
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func set_accent(accent: Color) -> void:
		accent_col = accent
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 20.0:
			return
		var ch: float = minf(h * 0.44, 34.0)
		var outer := PackedVector2Array([
			Vector2(2.0, h * 0.5),
			Vector2(ch, 2.0),
			Vector2(w - ch, 2.0),
			Vector2(w - 2.0, h * 0.5),
			Vector2(w - ch, h - 2.0),
			Vector2(ch, h - 2.0),
		])
		draw_colored_polygon(outer, bg_col)
		var top_hi := PackedVector2Array([
			Vector2(6.0, h * 0.46),
			Vector2(ch + 1.0, 4.0),
			Vector2(w - ch - 1.0, 4.0),
			Vector2(w - 6.0, h * 0.46),
		])
		draw_colored_polygon(top_hi, Color(1.0, 1.0, 1.0, 0.08))
		var loop := outer.duplicate()
		loop.append(outer[0])
		draw_polyline(loop, Color(accent_col.r, accent_col.g, accent_col.b, 0.30), 6.0, true)
		draw_polyline(loop, accent_col, 2.4, true)
		var inner := PackedVector2Array([
			Vector2(10.0, h * 0.5),
			Vector2(ch + 3.0, 7.0),
			Vector2(w - ch - 3.0, 7.0),
			Vector2(w - 10.0, h * 0.5),
			Vector2(w - ch - 3.0, h - 7.0),
			Vector2(ch + 3.0, h - 7.0),
		])
		var iloop := inner.duplicate()
		iloop.append(inner[0])
		draw_polyline(iloop, Color(accent_col.r, accent_col.g, accent_col.b, 0.32), 1.4, true)


static func hex_btn(txt: String, bg: Color, fs: int = 18, min_sz: Vector2 = Vector2(180, 50), rim: Color = Color(-1, -1, -1)) -> Button:
	return HexBulletButton.new(txt, bg, fs, min_sz, rim)
