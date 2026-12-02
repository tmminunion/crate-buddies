extends PanelContainer
# Bar perintah taktis cepat (Quick Command) yang muncul di atas tombol AI.
# Dipakai bersama di Team Deathmatch, Battle Royale, Survival Wave, dan Cup Ball.

signal command_selected(cmd_id: String, label: String, col: Color)

var _commands: Array = []
var _active_id: String = ""
var _btns: Dictionary = {}
var _row: HBoxContainer = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		visible = false

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.16, 0.94)
	sb.set_corner_radius_all(18)
	sb.border_color = Color(0.22, 0.88, 1.0, 0.80)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	sb.shadow_size = 14
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)

	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	add_child(_row)

func setup(commands: Array, initial_id: String = "") -> void:
	_commands = commands.duplicate(true)
	_btns.clear()
	if _row != null:
		for ch in _row.get_children():
			ch.queue_free()
	for cmd in _commands:
		var cid: String = String(cmd["id"])
		var lbl: String = String(cmd["label"])
		var col: Color = cmd["col"]
		var b := Button.new()
		b.text = lbl
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(92, 46)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
		b.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10))
		b.add_theme_constant_override("outline_size", 4)
		b.pressed.connect(func():
			set_active(cid)
			visible = false
			command_selected.emit(cid, lbl, col)
		)
		_row.add_child(b)
		_btns[cid] = {"btn": b, "col": col, "label": lbl}
	if initial_id != "":
		set_active(initial_id)
	elif not _commands.is_empty():
		set_active(String(_commands[0]["id"]))

func set_active(cmd_id: String) -> void:
	_active_id = cmd_id
	for cid in _btns.keys():
		var info: Dictionary = _btns[cid]
		var b: Button = info["btn"]
		var col: Color = info["col"]
		var on: bool = (String(cid) == _active_id)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col if on else col.darkened(0.45)
		sb.set_corner_radius_all(12)
		sb.border_color = Color(1.0, 0.86, 0.18) if on else Color(1, 1, 1, 0.22)
		sb.set_border_width_all(3 if on else 1)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		var hov := sb.duplicate() as StyleBoxFlat
		hov.bg_color = col.lightened(0.12)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", hov)

func get_active_info() -> Dictionary:
	for cmd in _commands:
		if String(cmd["id"]) == _active_id:
			return cmd
	return _commands[0] if not _commands.is_empty() else {"id": "", "label": "AI", "col": Color(0.10, 0.68, 0.56)}

func cycle_next() -> void:
	if _commands.is_empty():
		return
	var cur_idx: int = 0
	for i in range(_commands.size()):
		if String(_commands[i]["id"]) == _active_id:
			cur_idx = i
			break
	var next_cmd: Dictionary = _commands[(cur_idx + 1) % _commands.size()]
	var cid: String = String(next_cmd["id"])
	var lbl: String = String(next_cmd["label"])
	var col: Color = next_cmd["col"]
	set_active(cid)
	visible = false
	command_selected.emit(cid, lbl, col)

func toggle_open() -> void:
	cycle_next()

func close() -> void:
	visible = false
