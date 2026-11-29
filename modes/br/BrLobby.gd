extends VBoxContainer
# Lobi terisolasi untuk mode BATTLE ROYALE (16 Pemain · Zona Menyempit).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

const BR_RULES: Array = [
	{"id": "zone", "label": "Zona menyempit", "opts": [["slow", "Lambat"], ["normal", "Normal"], ["fast", "Cepat"]]},
	{"id": "loot", "label": "Jumlah peti", "opts": [["low", "Sedikit"], ["normal", "Normal"], ["high", "Banyak"]]},
	{"id": "respawn", "label": "Setelah kalah", "opts": [["off", "Eliminasi"], ["on", "Respawn 10 dtk"]]},
]
const BR_COLORS: Dictionary = {
	"zone": Color(0.92, 0.28, 0.28),
	"loot": Color(0.98, 0.62, 0.12),
	"respawn": Color(0.40, 0.42, 0.96),
}
const ZONE_PHASES: Dictionary = {"slow": 5, "normal": 4, "fast": 3}
const ZONE_NAMES: Dictionary = {"slow": "lambat", "normal": "normal", "fast": "cepat"}

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _br_opts: Dictionary = {"zone": "normal", "loot": "normal", "respawn": "off"}
var _br_preview: ZonePreview
var _br_preview_note: Label
var _br_team_pill: Label
var _br_map_cards: Dictionary = {}
var _br_btns: Dictionary = {}


class ZonePreview extends Control:
	const _MapLoader = preload("res://scripts/MapLoader.gd")
	const _TeamColors = preload("res://scripts/TeamColors.gd")
	const COMPASS: Array = ["N", "E", "S", "W"]
	var def: Dictionary = {}
	var phases: int = 4
	var _t: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 268)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(d: Dictionary, ph: int) -> void:
		def = d
		phases = ph
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _ellipse(c: Vector2, r: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(28):
			var a := TAU * float(i) / 28.0
			pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		return pts

	func _draw() -> void:
		var sz := size
		if def.is_empty() or sz.x < 20.0:
			return
		var menu: Dictionary = def["menu"]
		var ground: Color = _MapLoader.color(menu["ground"])

		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.09, 0.17, 1.0)
		bg.set_corner_radius_all(18)
		bg.border_color = Color(0.05, 0.08, 0.14, 1.0)
		bg.set_border_width_all(3)
		draw_style_box(bg, Rect2(Vector2.ZERO, sz))

		var hx: float = float(def["arena"]["half_x"])
		var hz: float = float(def["arena"]["half_z"])
		var pad := 16.0
		var k: float = minf((sz.x - pad * 2.0) / (hx * 2.0), (sz.y - pad * 2.0) / (hz * 2.0))
		var ctr := sz * 0.5
		var arena := Rect2(ctr - Vector2(hx, hz) * k, Vector2(hx, hz) * 2.0 * k)
		var gsb := StyleBoxFlat.new()
		gsb.bg_color = ground
		gsb.set_corner_radius_all(10)
		gsb.border_color = ground.darkened(0.45)
		gsb.set_border_width_all(3)
		draw_style_box(gsb, arena)

		var water: Color = _MapLoader.color(def["palette"].get("water", [0.2, 0.5, 0.9]))
		for l in def["lakes"]:
			var lc: Vector2 = ctr + Vector2(float(l[0]), float(l[1])) * k
			draw_colored_polygon(_ellipse(lc, Vector2(float(l[2]), float(l[3])) * k), Color(water.r, water.g, water.b, 0.9))

		var r0: float = minf(hx, hz) * k * 0.98
		var rf: float = minf(hx, hz) * k * 0.16
		var safe := Color(0.25, 0.92, 1.0)
		for i in range(phases):
			var f: float = float(i) / float(maxi(phases - 1, 1))
			draw_arc(ctr, lerpf(r0, rf, f), 0.0, TAU, 72, Color(safe.r, safe.g, safe.b, 0.32 + 0.5 * f), 2.0 + f * 1.5, true)
		draw_circle(ctr, rf, Color(safe.r, safe.g, safe.b, 0.18 + 0.06 * sin(_t * 3.0)))

		var cyc: float = fmod(_t * 0.28, 1.0)
		var storm_r: float = lerpf(r0, rf, cyc * cyc)
		draw_arc(ctr, storm_r, 0.0, TAU, 72, Color(1.0, 0.30, 0.28, 0.75 * (1.0 - cyc * 0.5)), 3.5, true)

		draw_circle(ctr, 7.0, Color(0.05, 0.08, 0.14))
		draw_circle(ctr, 5.0, Color(1.0, 0.80, 0.14))

		var bases: Array = def["bases"]
		var font := ThemeDB.fallback_font
		for i in range(mini(bases.size(), 4)):
			var b: Array = bases[i]
			var p: Vector2 = ctr + Vector2(float(b[0]), float(b[1])) * k
			draw_circle(p, 12.0, Color(0.05, 0.08, 0.14))
			draw_circle(p, 9.5, _TeamColors.palette(i)["main"])
			draw_string(font, p + Vector2(-4.0, 5.0), String(COMPASS[i]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(1, 1, 1))


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var back := UiTheme.btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(138, 48))
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)
	var title := UiTheme.label("BATTLE ROYALE · 16 PEMAIN", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("OFFLINE · AI", UiTheme.COL_GREEN, Color(1, 1, 1)))
	head.add_child(UiTheme.pill("PERSIAPAN", UiTheme.COL_ORANGE, Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(520, 0)
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(UiTheme.label("PETA & ZONA AKHIR", 15, UiTheme.COL_GOLD, 5))
	_br_preview = ZonePreview.new()
	lv.add_child(_br_preview)
	_br_preview_note = UiTheme.label("", 12, UiTheme.COL_MUTED)
	lv.add_child(_br_preview_note)
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	lv.add_child(map_row)
	for key in MapLoader.list_ids():
		var card := UiTheme.make_map_card(key, func(k: String):
			_state["map"] = k
			state_changed.emit(_state.duplicate())
		)
		map_row.add_child(card)
		_br_map_cards[key] = card

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	var rules := PanelContainer.new()
	rules.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 14))
	right.add_child(rules)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rules.add_child(rv)
	rv.add_child(UiTheme.label("ATURAN MAIN", 15, UiTheme.COL_GOLD, 5))
	for rule in BR_RULES:
		rv.add_child(_make_rule_row(String(rule["label"]), String(rule["id"]), rule["opts"]))
	var diff_opts: Array = []
	for k in UiTheme.DIFF_KEYS:
		diff_opts.append([k, String(UiTheme.DIFFS[k]["name"])])
	rv.add_child(_make_rule_row("Level AI", "diff", diff_opts))

	var sum := HBoxContainer.new()
	sum.alignment = BoxContainer.ALIGNMENT_CENTER
	sum.add_theme_constant_override("separation", 8)
	right.add_child(sum)
	sum.add_child(UiTheme.pill("16 PEMAIN · 4 SKUAD", UiTheme.COL_ORANGE, Color(1, 1, 1)))
	_br_team_pill = UiTheme.pill("SKUAD: BIRU DONGKER", Color(0.09, 0.20, 0.50), Color(1, 1, 1))
	sum.add_child(_br_team_pill)

	var note := UiTheme.label("Zona menyempit & eliminasi masih tahap persiapan. Pertandingan berjalan sebagai uji coba dengan peta dan level AI pilihanmu; aturan di atas sudah tersimpan untuk rilis berikutnya.", 12, UiTheme.COL_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	right.add_child(note)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := UiTheme.btn("MULAI UJI COBA ▶", UiTheme.COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func(): start_mode_requested.emit("br", _br_opts.duplicate()))
	right.add_child(start)

func _make_rule_row(lbl_txt: String, group: String, opts: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := UiTheme.label(lbl_txt, 16, UiTheme.COL_TEXT, 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(132, 0)
	row.add_child(l)
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 24, UiTheme.COL_OUTLINE, 3, 5, 5))
	row.add_child(seg)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	seg.add_child(h)
	for o in opts:
		var key: String = o[0]
		var b := Button.new()
		b.text = String(o[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 15)
		var g_cap: String = group
		var k_cap: String = key
		b.pressed.connect(func():
			if g_cap == "diff":
				_state["diff"] = k_cap
				state_changed.emit(_state.duplicate())
			else:
				_br_opts[g_cap] = k_cap
				sync_state(_state)
		)
		h.add_child(b)
		_br_btns[group + ":" + key] = b
	return row

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _br_preview == null:
		return
	var map_id: String = String(_state["map"])
	var diff_id: String = String(_state["diff"])
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	for k in _br_map_cards.keys():
		var card: PanelContainer = _br_map_cards[k]
		var on: bool = k == map_id
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, UiTheme.COL_GOLD if on else UiTheme.COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for key in _br_btns.keys():
		var parts: PackedStringArray = String(key).split(":")
		var grp: String = parts[0]
		var val: String = parts[1]
		var sel: bool = (diff_id == val) if grp == "diff" else (String(_br_opts[grp]) == val)
		var col: Color = UiTheme.DIFFS[val]["col"] if grp == "diff" else BR_COLORS[grp]
		UiTheme.style_segment(_br_btns[key], sel, col)
	var def: Dictionary = MapLoader.load_map(map_id)
	var phases: int = int(ZONE_PHASES[_br_opts["zone"]])
	_br_preview.setup(def, phases)
	var ar: Dictionary = def["arena"]
	_br_preview_note.text = "%s · arena %d×%d · %d fase zona (%s) · zona akhir di plato tengah" % [
		String(def["menu"]["name"]), int(float(ar["half_x"]) * 2.0), int(float(ar["half_z"]) * 2.0),
		phases, String(ZONE_NAMES[_br_opts["zone"]])]
	_br_team_pill.text = "SKUAD: " + TeamColors.color_name(pc).to_upper()
	var tsb := UiTheme.comic_box(pp["main"], 14, UiTheme.COL_OUTLINE, 3, 4)
	tsb.content_margin_left = 12
	tsb.content_margin_right = 12
	tsb.content_margin_top = 5
	tsb.content_margin_bottom = 5
	_br_team_pill.add_theme_stylebox_override("normal", tsb)
