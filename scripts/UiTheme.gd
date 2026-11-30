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

const MAP_THUMBS: Dictionary = {
	"island": preload("res://assets/maps/island.png"),
	"canyon": preload("res://assets/maps/canyon.png"),
	"factory": preload("res://assets/maps/factory.png"),
	"arctic": preload("res://assets/maps/arctic.png"),
}

# Palet Cyberpunk Esports Modern (kaca gelap transparan + neon cyan & emas)
const COL_OUTLINE := Color(0.14, 0.72, 0.98, 0.78)
const COL_PANEL := Color(0.03, 0.08, 0.20, 0.88)
const COL_CARD := Color(0.05, 0.13, 0.29, 0.90)
const COL_CARD_ON := Color(0.08, 0.26, 0.50, 0.96)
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

	var rim: Color = col.lightened(0.42)
	var sb := comic_box(col, 16, rim, 2, 4)
	sb.shadow_color = Color(col.r, col.g, col.b, 0.55)
	sb.shadow_size = 14
	sb.content_margin_bottom = 3
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.14)
	hov.shadow_size = 18
	var prs := comic_box(col.darkened(0.12), 16, rim, 2, 2)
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
		sb = comic_box(col, 12, col.lightened(0.45), 2, 3)
		sb.shadow_color = Color(col.r, col.g, col.b, 0.55)
		sb.shadow_size = 10
	else:
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.11, 0.22, 0.75)
		sb.border_color = Color(0.22, 0.42, 0.68, 0.45)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(12)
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

static func style_swatch(b: Button, col: Color, selected: bool, label_txt: String = "") -> void:
	var border_col := Color(1.0, 0.94, 0.55) if selected else col.lightened(0.32)
	var radius: int = 12 if label_txt != "" else 20
	var sb := comic_box(col, radius, border_col, 3 if selected else 2, 4 if selected else 2)
	sb.shadow_color = Color(col.r, col.g, col.b, 0.78 if selected else 0.28)
	sb.shadow_size = 14 if selected else 6
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.16)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	if label_txt != "":
		var short_nm: String = label_txt.split(" ")[0]
		b.text = ("⚑ " + short_nm) if selected else short_nm
		b.add_theme_font_size_override("font_size", 15 if selected else 14)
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
		box.custom_minimum_size = Vector2(260, 68)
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

static func _load_map_tex(key: String) -> Texture2D:
	if MAP_THUMBS.has(key) and MAP_THUMBS[key] != null:
		return MAP_THUMBS[key]
	for ext in ["jpg", "png"]:
		var p: String = "res://assets/maps/%s.%s" % [key, ext]
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	return null

# ---------------------------------------------------------------- SWIPEABLE FUTURISTIC MAP CAROUSEL
class MapCarousel extends VBoxContainer:
	signal map_selected(map_id: String)
	var _keys: Array = []
	var _idx: int = 0
	var _slots: Array = []
	var _dots: Array = []
	var _drag_x: float = 0.0
	var _dragging: bool = false

	func _init(map_keys: Array) -> void:
		_keys = map_keys.duplicate()
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("separation", 8)
		_build()

	func _build() -> void:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		add_child(row)

		var prev_b := UiTheme.btn("◀", Color(0.06, 0.16, 0.36), 22, Vector2(44, 64))
		prev_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		prev_b.pressed.connect(func(): _step(-1))
		row.add_child(prev_b)

		var stage := HBoxContainer.new()
		stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.alignment = BoxContainer.ALIGNMENT_CENTER
		stage.add_theme_constant_override("separation", 10)
		stage.gui_input.connect(_on_stage_input)
		row.add_child(stage)

		_slots.clear()
		for pos in range(3):
			var is_center: bool = (pos == 1)
			var wrap := MarginContainer.new()
			wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
			wrap.size_flags_stretch_ratio = 1.65 if is_center else 0.78
			wrap.add_theme_constant_override("margin_top", 0 if is_center else 22)
			wrap.add_theme_constant_override("margin_bottom", 0 if is_center else 22)
			stage.add_child(wrap)

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", UiTheme.comic_box(
				Color(0.04, 0.10, 0.24, 0.96), 16,
				UiTheme.COL_GOLD if is_center else Color(0.16, 0.62, 0.95, 0.72),
				4 if is_center else 2, 8 if is_center else 4, 4
			))
			wrap.add_child(card)

			var clip := PanelContainer.new()
			clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
			clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var csb := StyleBoxFlat.new()
			csb.bg_color = Color(1, 1, 1, 1)
			csb.set_corner_radius_all(12)
			clip.add_theme_stylebox_override("panel", csb)
			card.add_child(clip)

			var frame := Control.new()
			frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
			clip.add_child(frame)

			var pic := TextureRect.new()
			pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.modulate = Color(1, 1, 1, 1) if is_center else Color(0.68, 0.76, 0.92, 0.88)
			frame.add_child(pic)

			var rib := PanelContainer.new()
			rib.anchor_left = 0.0; rib.anchor_right = 1.0
			rib.anchor_top = 1.0; rib.anchor_bottom = 1.0
			rib.offset_top = -36.0 if is_center else -28.0
			rib.offset_bottom = 0.0
			var rsb := StyleBoxFlat.new()
			rsb.bg_color = Color(0.02, 0.06, 0.16, 0.84)
			rib.add_theme_stylebox_override("panel", rsb)
			frame.add_child(rib)

			var nm_lbl := UiTheme.label("MAP", 19 if is_center else 13, Color(1, 1, 1) if is_center else Color(0.80, 0.90, 1.0), 5 if is_center else 3)
			nm_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			rib.add_child(nm_lbl)

			var chk: PanelContainer = null
			if is_center:
				chk = PanelContainer.new()
				chk.anchor_left = 1.0; chk.anchor_right = 1.0
				chk.anchor_top = 0.0; chk.anchor_bottom = 0.0
				chk.offset_left = -38.0; chk.offset_right = -6.0
				chk.offset_top = 6.0; chk.offset_bottom = 38.0
				var chk_sb := StyleBoxFlat.new()
				chk_sb.bg_color = UiTheme.COL_GOLD
				chk_sb.border_color = Color(0.12, 0.08, 0.02)
				chk_sb.set_border_width_all(2)
				chk_sb.set_corner_radius_all(8)
				chk.add_theme_stylebox_override("panel", chk_sb)
				var cl := UiTheme.label("✓", 18, Color(0.08, 0.06, 0.02), 2)
				cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				chk.add_child(cl)
				frame.add_child(chk)

			UiTheme.ignore_mouse(card)
			var delta: int = pos - 1
			if delta != 0:
				UiTheme.make_tap(card, func(): _step(delta))
			_slots.append({"pic": pic, "lbl": nm_lbl})

		var next_b := UiTheme.btn("▶", Color(0.06, 0.16, 0.36), 22, Vector2(44, 64))
		next_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		next_b.pressed.connect(func(): _step(1))
		row.add_child(next_b)

		var dots_row := HBoxContainer.new()
		dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
		dots_row.add_theme_constant_override("separation", 8)
		add_child(dots_row)
		_dots.clear()
		for i in range(_keys.size()):
			var dot := PanelContainer.new()
			dot.custom_minimum_size = Vector2(12, 10)
			var idx_cap: int = i
			UiTheme.make_tap(dot, func(): _set_idx(idx_cap, true))
			dots_row.add_child(dot)
			_dots.append(dot)
		_refresh()

	func _on_stage_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb: InputEventMouseButton = ev
			if mb.pressed:
				_dragging = true
				_drag_x = mb.position.x
			elif _dragging:
				_dragging = false
				var dx: float = mb.position.x - _drag_x
				if absf(dx) > 36.0:
					_step(-1 if dx > 0.0 else 1)

	func _step(delta: int) -> void:
		if _keys.is_empty():
			return
		_set_idx((_idx + delta + _keys.size()) % _keys.size(), true)

	func _set_idx(new_idx: int, emit_sig: bool) -> void:
		if _keys.is_empty():
			return
		_idx = clampi(new_idx, 0, _keys.size() - 1)
		_refresh()
		if emit_sig:
			map_selected.emit(String(_keys[_idx]))

	func set_selected(map_id: String) -> void:
		var found: int = _keys.find(map_id)
		if found >= 0:
			_set_idx(found, false)

	func _refresh() -> void:
		var n: int = _keys.size()
		if n == 0:
			return
		for pos in range(3):
			var k_idx: int = (_idx + pos - 1 + n) % n
			var key: String = String(_keys[k_idx])
			var def: Dictionary = MapLoader.load_map(key)
			var nm: String = String(def["menu"]["name"])
			var slot: Dictionary = _slots[pos]
			(slot["pic"] as TextureRect).texture = UiTheme._load_map_tex(key)
			(slot["lbl"] as Label).text = nm
		for i in range(_dots.size()):
			var on: bool = (i == _idx)
			var d: PanelContainer = _dots[i]
			d.custom_minimum_size = Vector2(22 if on else 10, 10)
			var dsb := StyleBoxFlat.new()
			dsb.bg_color = UiTheme.COL_GOLD if on else Color(0.26, 0.48, 0.78, 0.55)
			dsb.set_corner_radius_all(5)
			d.add_theme_stylebox_override("panel", dsb)

# ---------------------------------------------------------------- FUTURISTIC 4-BUDDY SQUAD STAGE
class SquadStage extends VBoxContainer:
	signal color_selected(pc: int)
	var _pc: int = 0
	var _stage_pic: TextureRect = null
	var _fallback_avatars: Array = []
	var _swatches: Dictionary = {}
	var _stage_panel: PanelContainer = null

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("separation", 10)
		_build()

	func _build() -> void:
		var stage_row := HBoxContainer.new()
		stage_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage_row.add_theme_constant_override("separation", 6)
		add_child(stage_row)

		var prev_c := UiTheme.btn("◀", Color(0.06, 0.16, 0.36), 22, Vector2(40, 60))
		prev_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		prev_c.pressed.connect(func(): _pick((_pc - 1 + TeamColors.NAMES.size()) % TeamColors.NAMES.size()))
		stage_row.add_child(prev_c)

		_stage_panel = PanelContainer.new()
		_stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_stage_panel.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.03, 0.08, 0.22, 0.94), 18, Color(0.14, 0.84, 1.0, 0.90), 3, 6, 4))
		stage_row.add_child(_stage_panel)

		if ResourceLoader.exists("res://assets/squad/squad_0.jpg"):
			var clip := PanelContainer.new()
			clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
			clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var csb := StyleBoxFlat.new()
			csb.bg_color = Color(1, 1, 1, 1)
			csb.set_corner_radius_all(14)
			clip.add_theme_stylebox_override("panel", csb)
			_stage_panel.add_child(clip)
			_stage_pic = TextureRect.new()
			_stage_pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_stage_pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_stage_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_stage_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			clip.add_child(_stage_pic)
		else:
			var fb := HBoxContainer.new()
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fb.size_flags_vertical = Control.SIZE_EXPAND_FILL
			fb.alignment = BoxContainer.ALIGNMENT_CENTER
			fb.add_theme_constant_override("separation", 6)
			_stage_panel.add_child(fb)
			for i in range(4):
				var av := UiTheme.BuddyPortrait.new(96, 136, i == 0, false)
				av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				av.size_flags_vertical = Control.SIZE_EXPAND_FILL
				fb.add_child(av)
				_fallback_avatars.append(av)

		var next_c := UiTheme.btn("▶", Color(0.06, 0.16, 0.36), 22, Vector2(40, 60))
		next_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		next_c.pressed.connect(func(): _pick((_pc + 1) % TeamColors.NAMES.size()))
		stage_row.add_child(next_c)

		# Panel pemilih warna tim futuristik
		var color_box := PanelContainer.new()
		color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		color_box.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.04, 0.10, 0.24, 0.92), 18, Color(0.14, 0.78, 1.0, 0.65), 2, 4, 10))
		add_child(color_box)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		color_box.add_child(cv)
		var clbl := UiTheme.label("PILIH WARNA TIM", 14, Color(0.68, 0.92, 1.0), 4)
		clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cv.add_child(clbl)

		var bar := HBoxContainer.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_theme_constant_override("separation", 10)
		cv.add_child(bar)
		for i in range(TeamColors.NAMES.size()):
			var sw := Button.new()
			sw.focus_mode = Control.FOCUS_NONE
			sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sw.custom_minimum_size = Vector2(0, 50)
			var idx_cap: int = i
			sw.pressed.connect(func(): _pick(idx_cap))
			bar.add_child(sw)
			_swatches[i] = sw
		set_team_color(0)

	func _pick(idx: int) -> void:
		set_team_color(idx)
		color_selected.emit(idx)

	func set_team_color(pc: int) -> void:
		_pc = clampi(pc, 0, TeamColors.NAMES.size() - 1)
		var pal: Dictionary = TeamColors.palette(_pc)
		if _stage_pic != null:
			var p: String = "res://assets/squad/squad_%d.jpg" % _pc
			if ResourceLoader.exists(p):
				_stage_pic.texture = load(p) as Texture2D
		for av in _fallback_avatars:
			av.set_team_color_idx(_pc)
		if _stage_panel != null:
			_stage_panel.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.03, 0.08, 0.22, 0.94), 18, pal["glow"], 3, 6, 4))
		for i in _swatches.keys():
			var ip: Dictionary = TeamColors.palette(int(i))
			var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
			UiTheme.style_swatch(_swatches[i], ip["main"], int(i) == _pc, nm)
