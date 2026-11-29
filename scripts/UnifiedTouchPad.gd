extends Control
# Kontrol Sentuh Multi-Touch Terpadu (Gaya Deathmatch untuk SELURUH Mode Game).
# Menangani multi-touch asli (_input dengan index jari) sehingga gerak + tembak/drift/tendang
# bersamaan 100% responsif di Android dengan tampilan tombol bulat berikon vektor seragam.

signal button_pressed(btn_id: String)
signal button_released(btn_id: String)

var joystick_vector: Vector2 = Vector2.ZERO
var show_joystick: bool = true

var _joy_center: Vector2 = Vector2(155.0, 560.0)
var _joy_radius: float = 82.0
var _joy_knob_pos: Vector2 = Vector2(155.0, 560.0)
var _joy_touch_id: int = -1

# Daftar tombol bulat kanan bawah: {id, icon, label, col, r, pos, touch_id, pressed}
var _buttons: Array = []

func setup_buttons(btn_specs: Array, enable_joystick: bool = true) -> void:
	show_joystick = enable_joystick
	_buttons.clear()
	for sp in btn_specs:
		_buttons.append({
			"id": String(sp["id"]),
			"icon": String(sp.get("icon", "fire")),   # fire | dash | switch | crate | gas | brake | drift | kick | item
			"label": String(sp.get("label", "")),
			"col": sp.get("col", Color(0.92, 0.24, 0.24)),
			"r": float(sp.get("r", 48.0)),
			"off": sp.get("off", Vector2(-112.0, -118.0)), # offset dari pojok kanan bawah
			"pos": Vector2.ZERO,
			"touch_id": -1,
			"pressed": false,
		})
	_reposition()

func update_button(btn_id: String, new_label: String, new_col: Color) -> void:
	for b in _buttons:
		if String(b["id"]) == btn_id:
			b["label"] = new_label
			b["col"] = new_col
			queue_redraw()
			return

func is_held(btn_id: String) -> bool:
	for b in _buttons:
		if String(b["id"]) == btn_id:
			return bool(b["pressed"])
	return false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_reposition)
	_reposition()

func _reposition() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	size = vp
	_joy_center = Vector2(152.0, vp.y - 148.0)
	if _joy_touch_id == -1:
		_joy_knob_pos = _joy_center
	for b in _buttons:
		var off: Vector2 = b["off"]
		b["pos"] = Vector2(vp.x + off.x, vp.y + off.y)
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			_handle_down(st.index, st.position)
		else:
			_handle_up(st.index)
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			_update_joy(sd.position)
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_handle_down(99, mb.position)
			else:
				_handle_up(99)
	elif ev is InputEventMouseMotion and _joy_touch_id == 99:
		_update_joy((ev as InputEventMouseMotion).position)

func _handle_down(tid: int, pos: Vector2) -> void:
	# 1. Cek tombol bulat terdekat di kanan bawah
	var best_b: Dictionary = {}
	var best_d: float = INF
	for b in _buttons:
		var d: float = pos.distance_to(b["pos"])
		if d <= float(b["r"]) + 20.0 and d < best_d:
			best_d = d
			best_b = b
	if not best_b.is_empty():
		best_b["touch_id"] = tid
		best_b["pressed"] = true
		button_pressed.emit(String(best_b["id"]))
		queue_redraw()
		return

	# 2. Cek area joystick kiri bawah
	if show_joystick and _joy_touch_id == -1:
		var vp: Vector2 = get_viewport_rect().size
		if pos.x < vp.x * 0.45 and pos.y > vp.y * 0.35:
			_joy_touch_id = tid
			_joy_center = Vector2(clampf(pos.x, 108.0, vp.x * 0.36), clampf(pos.y, vp.y * 0.48, vp.y - 108.0))
			_update_joy(pos)

func _handle_up(tid: int) -> void:
	if tid == _joy_touch_id:
		_joy_touch_id = -1
		joystick_vector = Vector2.ZERO
		_joy_knob_pos = _joy_center
		queue_redraw()
	for b in _buttons:
		if int(b["touch_id"]) == tid:
			b["touch_id"] = -1
			b["pressed"] = false
			button_released.emit(String(b["id"]))
			queue_redraw()

func _update_joy(pos: Vector2) -> void:
	var delta_v: Vector2 = pos - _joy_center
	var clamped: Vector2 = delta_v.limit_length(_joy_radius)
	_joy_knob_pos = _joy_center + clamped
	joystick_vector = clamped / _joy_radius
	queue_redraw()

func _draw() -> void:
	# 1. Joystick Virtual (gaya futuristik Deathmatch)
	if show_joystick:
		draw_circle(_joy_center, _joy_radius, Color(0.05, 0.09, 0.17, 0.50))
		draw_arc(_joy_center, _joy_radius, 0.0, TAU, 48, Color(0.22, 0.88, 1.0, 0.72), 3.0, true)
		draw_circle(_joy_knob_pos, 32.0, Color(0.22, 0.88, 1.0, 0.88))
		draw_arc(_joy_knob_pos, 32.0, 0.0, TAU, 32, Color(1, 1, 1, 0.92), 3.0, true)

	# 2. Tombol Bulat Berikon Vektor (seragam di semua mode)
	var font := ThemeDB.fallback_font
	for b in _buttons:
		var c: Vector2 = b["pos"]
		var r: float = float(b["r"])
		var col: Color = b["col"]
		var prs: bool = bool(b["pressed"])
		var draw_r: float = r * (0.93 if prs else 1.0)
		var bg := col.lightened(0.18) if prs else Color(col.r, col.g, col.b, 0.88)
		draw_circle(c + Vector2(0, 4), draw_r, Color(0.02, 0.04, 0.09, 0.55))
		draw_circle(c, draw_r, bg)
		draw_arc(c, draw_r, 0.0, TAU, 40, Color(1, 1, 1, 0.92), 4.0 if prs else 3.0, true)
		_draw_icon(String(b["icon"]), c, draw_r * 0.44)
		var lbl: String = String(b["label"])
		if lbl != "":
			var bw: float = maxf(draw_r * 1.65, float(lbl.length()) * 7.8 + 14.0)
			var bh: float = 20.0
			var br := Rect2(c.x - bw * 0.5, c.y + draw_r - 9.0, bw, bh)
			draw_rect(br, Color(0.04, 0.07, 0.14, 0.90), true)
			draw_rect(br, col.lightened(0.25), false, 1.8)
			draw_string(font, Vector2(br.position.x, br.position.y + 15.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(1, 1, 1))

func _draw_icon(kind: String, c: Vector2, s: float) -> void:
	var w := Color(1, 1, 1, 0.96)
	if kind == "fire":
		# Crosshair bidik ala Deathmatch
		draw_arc(c, s * 0.72, 0.0, TAU, 28, w, 3.2, true)
		draw_circle(c, s * 0.18, w)
		draw_line(c + Vector2(-s, 0), c + Vector2(-s * 0.35, 0), w, 3.0)
		draw_line(c + Vector2(s * 0.35, 0), c + Vector2(s, 0), w, 3.0)
		draw_line(c + Vector2(0, -s), c + Vector2(0, -s * 0.35), w, 3.0)
		draw_line(c + Vector2(0, s * 0.35), c + Vector2(0, s), w, 3.0)
	elif kind == "dash" or kind == "drift":
		# Petir cepat
		var pts := PackedVector2Array([
			c + Vector2(s * 0.15, -s * 0.9),
			c + Vector2(-s * 0.48, s * 0.08),
			c + Vector2(s * 0.06, s * 0.08),
			c + Vector2(-s * 0.18, s * 0.9),
			c + Vector2(s * 0.50, -s * 0.12),
			c + Vector2(-s * 0.05, -s * 0.12),
		])
		draw_colored_polygon(pts, w)
	elif kind == "switch":
		# Panah putar ganti rekan
		draw_arc(c, s * 0.68, -0.4, 2.3, 18, w, 3.4, true)
		draw_arc(c, s * 0.68, PI - 0.4, PI + 2.3, 18, w, 3.4, true)
	elif kind == "crate" or kind == "item":
		# Kotak loot / item
		draw_rect(Rect2(c - Vector2(s * 0.65, s * 0.65), Vector2(s * 1.3, s * 1.3)), w, false, 3.2)
		draw_line(c + Vector2(-s * 0.65, -s * 0.65), c + Vector2(s * 0.65, s * 0.65), w, 2.5)
		draw_line(c + Vector2(s * 0.65, -s * 0.65), c + Vector2(-s * 0.65, s * 0.65), w, 2.5)
	elif kind == "gas":
		# Panah ke atas (GAS)
		var pts := PackedVector2Array([c + Vector2(0, -s * 0.8), c + Vector2(-s * 0.72, s * 0.55), c + Vector2(s * 0.72, s * 0.55)])
		draw_colored_polygon(pts, w)
	elif kind == "brake":
		# Panah ke bawah (REM)
		var pts := PackedVector2Array([c + Vector2(0, s * 0.8), c + Vector2(-s * 0.72, -s * 0.55), c + Vector2(s * 0.72, -s * 0.55)])
		draw_colored_polygon(pts, w)
	elif kind == "kick":
		# Bola tendang
		draw_arc(c, s * 0.72, 0.0, TAU, 24, w, 3.4, true)
		draw_circle(c, s * 0.28, w)
	elif kind == "order":
		# Bendera komando taktis AI
		draw_line(c + Vector2(-s * 0.48, s * 0.78), c + Vector2(-s * 0.48, -s * 0.78), w, 3.4)
		var fpts := PackedVector2Array([
			c + Vector2(-s * 0.48, -s * 0.75),
			c + Vector2(s * 0.68, -s * 0.36),
			c + Vector2(-s * 0.48, 0.08),
		])
		draw_colored_polygon(fpts, w)
