extends Control
# Kontrol Sentuh Multi-Touch Terpadu (Gaya Deathmatch untuk SELURUH Mode Game).
# Menangani multi-touch asli (_input dengan index jari) sehingga gerak + tembak/drift/tendang
# bersamaan 100% responsif di Android dengan tampilan tombol bulat berikon vektor seragam.

signal button_pressed(btn_id: String)
signal button_released(btn_id: String)

var joystick_vector: Vector2 = Vector2.ZERO
var _toast_text: String = ""
var _toast_col: Color = Color(1, 1, 1)
var _toast_t: float = 0.0
var show_joystick: bool = true

var _joy_center: Vector2 = Vector2(155.0, 560.0)
var _joy_radius: float = 82.0
var _joy_knob_pos: Vector2 = Vector2(155.0, 560.0)
var _joy_touch_id: int = -1

# Daftar tombol bulat kanan bawah: {id, icon, label, col, r, pos, touch_id, pressed}
var _buttons: Array = []
var _glow_ids: Dictionary = {}   # id tombol yang menyala berdenyut (mis. item siap pakai)
var _glow_t: float = 0.0
var _fills: Dictionary = {}      # id tombol -> {"r": 0..1, "l": terkunci}; cincin tangki (mis. NOS) di sekeliling tombol

# Nyalakan / matikan denyut cahaya pada tombol (aditif: mode lain tidak terpengaruh)
func set_button_glow(btn_id: String, on: bool) -> void:
	if on == _glow_ids.has(btn_id):
		return
	if on:
		_glow_ids[btn_id] = true
	else:
		_glow_ids.erase(btn_id)
	queue_redraw()

# cincin isi di sekeliling tombol (mis. tangki NOS): ratio 0..1, locked = merah (habis, menunggu isi ulang)
func set_button_fill(btn_id: String, ratio: float, locked: bool = false) -> void:
	var rr: float = snappedf(clampf(ratio, 0.0, 1.0), 0.01)
	if _fills.has(btn_id):
		var prev: Dictionary = _fills[btn_id]
		if is_equal_approx(float(prev["r"]), rr) and bool(prev["l"]) == locked:
			return
	_fills[btn_id] = {"r": rr, "l": locked}
	queue_redraw()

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

func update_button(btn_id: String, new_label: String, new_col: Color, new_icon: String = "") -> void:
	for b in _buttons:
		if String(b["id"]) == btn_id:
			var prev_label: String = String(b["label"])
			if new_label != "" and prev_label != "" and new_label != prev_label:
				_show_toast(new_label, new_col)
			b["label"] = new_label
			b["col"] = new_col
			if new_icon != "":
				b["icon"] = new_icon
			queue_redraw()
			return

# kapsul kaca singkat di atas layar: nama perintah/peran saat berganti (tombol sendiri tetap tanpa teks)
func _show_toast(txt: String, col: Color) -> void:
	_toast_text = txt
	_toast_col = col
	_toast_t = 1.6
	queue_redraw()

func _process(delta: float) -> void:
	if not _glow_ids.is_empty():
		_glow_t += delta
		queue_redraw()
	if _toast_t > 0.0:
		_toast_t = maxf(0.0, _toast_t - delta)
		queue_redraw()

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

func _draw_icon(kind: String, c: Vector2, s: float, w: Color = Color(1, 1, 1, 0.96)) -> void:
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
	elif kind == "pass":
		# Oper: panah lurus dengan bola kecil di pangkal
		draw_circle(c + Vector2(-s * 0.85, 0.0), s * 0.20, w)
		draw_line(c + Vector2(-s * 0.55, 0.0), c + Vector2(s * 0.55, 0.0), w, 3.6)
		draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.98, 0.0), c + Vector2(s * 0.42, -s * 0.52), c + Vector2(s * 0.42, s * 0.52)]), w)
	elif kind == "tackle":
		# Rebut: perisai lengkung menghadang di depan + panah dorong
		draw_arc(c + Vector2(s * 0.30, 0.0), s * 0.78, -PI * 0.5, PI * 0.5, 16, w, 4.0, true)
		draw_line(c + Vector2(-s * 0.95, 0.0), c + Vector2(s * 0.15, 0.0), w, 3.4)
		draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.40, 0.0), c + Vector2(-s * 0.08, -s * 0.38), c + Vector2(-s * 0.08, s * 0.38)]), w)
	elif kind == "turbo":
		_draw_icon("drift", c, s, w)
	elif kind == "missile":
		_draw_rocket(c, s, w)
	elif kind == "triple":
		for dx in [-0.78, 0.0, 0.78]:
			_draw_rocket(c + Vector2(s * float(dx), 0.0), s * 0.58, w)
	elif kind == "shield":
		var sp := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.7), c + Vector2(s * 0.8, -s * 0.7), c + Vector2(s * 0.8, s * 0.1), c + Vector2(0, s * 0.98), c + Vector2(-s * 0.8, s * 0.1)])
		draw_colored_polygon(sp, Color(w.r, w.g, w.b, w.a * 0.35))
		var sp2 := sp.duplicate()
		sp2.append(sp[0])
		draw_polyline(sp2, w, 3.4, true)
	elif kind == "bomb":
		draw_circle(c + Vector2(-s * 0.08, s * 0.2), s * 0.66, w)
		draw_line(c + Vector2(s * 0.30, -s * 0.30), c + Vector2(s * 0.60, -s * 0.68), w, 3.0)
		draw_line(c + Vector2(s * 0.60, -s * 0.68), c + Vector2(s * 0.92, -s * 0.52), w, 3.0)
		for ang in [0.0, 1.3, 2.6, 3.9, 5.2]:
			var d := Vector2(cos(float(ang)), sin(float(ang)))
			draw_line(c + Vector2(s * 0.92, -s * 0.52) + d * s * 0.10, c + Vector2(s * 0.92, -s * 0.52) + d * s * 0.28, w, 2.0)
	elif kind == "shock":
		draw_circle(c, s * 0.22, w)
		draw_arc(c, s * 0.52, 0.0, TAU, 24, w, 3.0, true)
		draw_arc(c, s * 0.92, 0.0, TAU, 32, Color(w.r, w.g, w.b, w.a * 0.7), 3.0, true)
	elif kind == "oil":
		# tetes oli + gelombang licin
		draw_circle(c + Vector2(0, s * 0.22), s * 0.52, w)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.85), c + Vector2(-s * 0.42, s * 0.05), c + Vector2(s * 0.42, s * 0.05)]), w)
		draw_arc(c + Vector2(0, s * 0.78), s * 0.62, 0.15, PI - 0.15, 14, Color(w.r, w.g, w.b, w.a * 0.7), 2.5, true)
	elif kind == "emp":
		# petir di dalam lingkaran gelombang
		draw_arc(c, s * 0.86, 0.0, TAU, 28, Color(w.r, w.g, w.b, w.a * 0.75), 3.0, true)
		draw_polyline(PackedVector2Array([c + Vector2(s * 0.14, -s * 0.62), c + Vector2(-s * 0.24, s * 0.06), c + Vector2(s * 0.08, s * 0.06), c + Vector2(-s * 0.16, s * 0.62)]), w, 4.0)
	elif kind == "mine":
		# ranjau: bola berduri
		draw_circle(c, s * 0.52, w)
		for k in range(8):
			var a: float = float(k) * TAU / 8.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * s * 0.52, c + d * s * 0.92, w, 3.0)
	elif kind == "well":
		# sumur gravitasi: lingkaran menyempit + titik pusat
		draw_circle(c, s * 0.16, w)
		draw_arc(c, s * 0.46, 0.0, TAU, 20, w, 3.0, true)
		draw_arc(c, s * 0.80, 0.4, TAU - 0.4, 26, Color(w.r, w.g, w.b, w.a * 0.7), 3.0, true)
	elif kind == "laser":
		# laser: pemancar + sinar diagonal + percikan di ujung
		draw_circle(c + Vector2(-s * 0.62, s * 0.52), s * 0.26, w)
		draw_line(c + Vector2(-s * 0.46, s * 0.38), c + Vector2(s * 0.78, -s * 0.62), w, 5.0)
		draw_line(c + Vector2(-s * 0.46, s * 0.38), c + Vector2(s * 0.78, -s * 0.62), Color(1, 1, 1, w.a * 0.7), 1.8)
		for k in range(4):
			var a2: float = -0.8 + float(k) * 0.55
			var d2 := Vector2(cos(a2), sin(a2))
			draw_line(c + Vector2(s * 0.78, -s * 0.62) + d2 * s * 0.10, c + Vector2(s * 0.78, -s * 0.62) + d2 * s * 0.30, w, 2.0)
	elif kind == "slow":
		# time slow: jam dengan dua jarum
		draw_arc(c, s * 0.82, 0.0, TAU, 28, w, 3.4, true)
		draw_line(c, c + Vector2(0, -s * 0.52), w, 3.6)
		draw_line(c, c + Vector2(s * 0.36, s * 0.14), w, 3.6)
		draw_circle(c, s * 0.10, w)
		for k in range(4):
			var a3: float = float(k) * TAU / 4.0
			draw_line(c + Vector2(cos(a3), sin(a3)) * s * 0.64, c + Vector2(cos(a3), sin(a3)) * s * 0.78, Color(w.r, w.g, w.b, w.a * 0.8), 2.4)
	elif kind == "skid":
		# drift: dua jejak ban melengkung (huruf S) + kepala panah
		for off_x in [-0.30, 0.30]:
			var sk := PackedVector2Array()
			for k in range(10):
				var t: float = float(k) / 9.0
				sk.append(c + Vector2((float(off_x) + 0.42 * sin(t * TAU * 0.85)) * s, (0.82 - 1.64 * t) * s))
			draw_polyline(sk, w, 3.6, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -s * 1.02), c + Vector2(-s * 0.30, -s * 0.62), c + Vector2(s * 0.30, -s * 0.62)]), w)
	elif kind == "empty":
		for i in range(6):
			var a0: float = float(i) * TAU / 6.0
			draw_arc(c, s * 0.72, a0, a0 + 0.55, 6, Color(w.r, w.g, w.b, w.a * 0.45), 3.0, true)

# ---------------------------------------------------------------- tampilan standar semua mode: kaca transparan 3D tanpa teks
func _draw_toast() -> void:
	if _toast_t <= 0.0 or _toast_text == "":
		return
	var vp: Vector2 = get_viewport_rect().size
	var font: Font = ThemeDB.fallback_font
	var fs: int = 22
	var tw: float = font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w: float = tw + 86.0
	var h: float = 46.0
	var a: float = clampf(minf(_toast_t / 0.4, (1.6 - _toast_t) / 0.15), 0.0, 1.0)
	var rect := Rect2(vp.x * 0.5 - w * 0.5, 112.0 - (1.0 - a) * 8.0, w, h)
	var side := StyleBoxFlat.new()
	side.bg_color = Color(0.02, 0.04, 0.09, 0.40 * a)
	side.set_corner_radius_all(23)
	draw_style_box(side, Rect2(rect.position + Vector2(0, 5), rect.size))
	var face := StyleBoxFlat.new()
	face.bg_color = Color(_toast_col.r, _toast_col.g, _toast_col.b, 0.40 * a)
	face.set_corner_radius_all(23)
	face.set_border_width_all(2)
	face.border_color = Color(1, 1, 1, 0.55 * a)
	draw_style_box(face, rect)
	draw_line(rect.position + Vector2(22, 3), rect.position + Vector2(rect.size.x - 22, 3), Color(1, 1, 1, 0.35 * a), 2.0)
	_draw_icon("order", rect.position + Vector2(30, h * 0.5), 10.0, Color(1, 1, 1, 0.95 * a))
	draw_string_outline(font, rect.position + Vector2(52, h * 0.5 + 8.0), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.03, 0.05, 0.10, 0.9 * a))
	draw_string(font, rect.position + Vector2(52, h * 0.5 + 8.0), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))

func _draw() -> void:
	_draw_toast()
	if show_joystick:
		var jc: Vector2 = _joy_center
		var jr: float = _joy_radius
		# piringan joystick: bayangan, kaca gelap tembus pandang, cincin dalam & luar
		draw_circle(jc + Vector2(0, 7), jr, Color(0, 0, 0, 0.16))
		draw_circle(jc, jr, Color(0.06, 0.10, 0.18, 0.22))
		draw_arc(jc, jr, 0.0, TAU, 56, Color(0.45, 0.90, 1.0, 0.50), 3.0, true)
		draw_arc(jc, jr * 0.62, 0.0, TAU, 40, Color(0.45, 0.90, 1.0, 0.18), 2.0, true)
		draw_arc(jc, jr - 3.0, deg_to_rad(200.0), deg_to_rad(340.0), 20, Color(1, 1, 1, 0.35), 3.0, true)
		# panah arah kiri / kanan
		for sgn in [-1.0, 1.0]:
			var tip: Vector2 = jc + Vector2(float(sgn) * jr * 0.80, 0.0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-float(sgn) * 12.0, -9.0), tip + Vector2(-float(sgn) * 12.0, 9.0)]), Color(1, 1, 1, 0.30))
		# tombol bola kaca 3D
		var kc: Vector2 = _joy_knob_pos
		draw_circle(kc + Vector2(0, 8), 33.0, Color(0, 0, 0, 0.22))
		draw_circle(kc + Vector2(0, 5), 33.0, Color(0.05, 0.30, 0.38, 0.55))
		draw_circle(kc, 33.0, Color(0.22, 0.88, 1.0, 0.34))
		draw_circle(kc, 24.0, Color(0.50, 0.95, 1.0, 0.16))
		draw_arc(kc, 33.0, 0.0, TAU, 32, Color(0.75, 0.97, 1.0, 0.85), 3.0, true)
		draw_arc(kc, 25.0, deg_to_rad(205.0), deg_to_rad(335.0), 16, Color(1, 1, 1, 0.55), 4.0, true)

	for b in _buttons:
		var c: Vector2 = b["pos"]
		var r: float = float(b["r"])
		var col: Color = b["col"]
		var prs: bool = bool(b["pressed"])
		var base_c := Color(col.r, col.g, col.b, 1.0)
		var press_off: float = 5.0 if prs else 0.0
		var face_c: Vector2 = c + Vector2(0, press_off)
		# tombol berdenyut (item siap pakai / muatan drift penuh): halo + cincin berputar
		if _glow_ids.has(String(b["id"])):
			var pulse: float = 0.5 + 0.5 * sin(_glow_t * 6.0)
			draw_circle(c, r + 14.0 + 6.0 * pulse, Color(base_c.r, base_c.g, base_c.b, 0.12 + 0.16 * pulse))
			draw_arc(c, r + 8.0, _glow_t * 2.2, _glow_t * 2.2 + TAU * 0.70, 40, base_c.lightened(0.5), 4.5, true)
			draw_arc(c, r + 8.0, _glow_t * 2.2 + TAU * 0.78, _glow_t * 2.2 + TAU * 0.93, 16, base_c.lightened(0.5), 4.5, true)
		# cincin tangki (NOS): latar gelap + isi searah jarum jam dari atas
		if _fills.has(String(b["id"])):
			var fd: Dictionary = _fills[String(b["id"])]
			var fr: float = clampf(float(fd["r"]), 0.0, 1.0)
			var fc: Color = Color(1.0, 0.25, 0.2) if bool(fd["l"]) else base_c.lightened(0.35)
			draw_arc(c, r + 7.0, 0.0, TAU, 40, Color(0, 0, 0, 0.38), 6.0, true)
			if fr > 0.01:
				draw_arc(c, r + 7.0, -PI * 0.5, -PI * 0.5 + TAU * fr, 48, fc, 6.0, true)
		# cahaya menyala saat ditekan
		if prs:
			draw_circle(c, r * 1.18, Color(base_c.r, base_c.g, base_c.b, 0.22))
		# bayangan di jalan + sisi tebal (efek extrude 3D)
		draw_circle(c + Vector2(0, 12), r * 0.98, Color(0, 0, 0, 0.18))
		if not prs:
			draw_circle(c + Vector2(0, 6), r, Color(base_c.r * 0.35, base_c.g * 0.35, base_c.b * 0.35, 0.62))
		else:
			draw_circle(c + Vector2(0, 2), r, Color(base_c.r * 0.35, base_c.g * 0.35, base_c.b * 0.35, 0.62))
		# permukaan kaca tembus pandang + kubah gradasi
		draw_circle(face_c, r, Color(base_c.r, base_c.g, base_c.b, 0.55 if prs else 0.34))
		for k in range(1, 5):
			var kr: float = r * (1.0 - float(k) * 0.16)
			draw_circle(face_c + Vector2(0, -float(k) * 1.4), kr, Color(1, 1, 1, 0.035 + float(k) * 0.008))
		# bevel: terang di atas, gelap di bawah
		draw_arc(face_c, r - 1.5, deg_to_rad(190.0), deg_to_rad(350.0), 24, Color(1, 1, 1, 0.80), 3.5, true)
		draw_arc(face_c, r - 1.5, deg_to_rad(10.0), deg_to_rad(170.0), 24, Color(0, 0, 0, 0.34), 3.5, true)
		draw_arc(face_c, r, 0.0, TAU, 40, Color(base_c.lightened(0.45).r, base_c.lightened(0.45).g, base_c.lightened(0.45).b, 0.70), 2.0, true)
		# kilau kaca (highlight)
		draw_arc(face_c, r * 0.72, deg_to_rad(205.0), deg_to_rad(320.0), 18, Color(1, 1, 1, 0.50), r * 0.10, true)
		# ikon (dengan bayangan lembut), tanpa teks
		var isz: float = r * 0.46
		_draw_icon(String(b["icon"]), face_c + Vector2(0, 2.5), isz, Color(0, 0, 0, 0.30))
		_draw_icon(String(b["icon"]), face_c, isz, Color(1, 1, 1, 0.97))

func _draw_rocket(c: Vector2, s: float, w: Color) -> void:
	draw_rect(Rect2(c + Vector2(-s * 0.26, -s * 0.40), Vector2(s * 0.52, s * 0.95)), w, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.26, -s * 0.40), c + Vector2(0, -s * 1.0), c + Vector2(s * 0.26, -s * 0.40)]), w)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.26, s * 0.15), c + Vector2(-s * 0.62, s * 0.80), c + Vector2(-s * 0.26, s * 0.55)]), w)
	draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.26, s * 0.15), c + Vector2(s * 0.62, s * 0.80), c + Vector2(s * 0.26, s * 0.55)]), w)

# true bila jari dengan indeks ini sedang dipakai joystick atau salah satu tombol (agar kamera tidak merebutnya)
func owns_touch(idx: int) -> bool:
	if idx == _joy_touch_id:
		return true
	for b in _buttons:
		if int(b["touch_id"]) == idx:
			return true
	return false
