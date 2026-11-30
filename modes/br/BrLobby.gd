extends VBoxContainer
# Lobi terisolasi untuk mode BATTLE ROYALE (32 / 16 Pemain · Zona Acak · Full-Screen).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

const BR_RULES: Array = [
	{"id": "zone", "label": "Zona menyempit", "opts": [["slow", "Lambat"], ["normal", "Normal"], ["fast", "Cepat"]]},
	{"id": "loot", "label": "Jumlah peti", "opts": [["low", "Sedikit"], ["normal", "Normal"], ["high", "Banyak"]]},
	{"id": "players", "label": "Jumlah pemain", "opts": [["16", "16"], ["32", "32"], ["64", "64"], ["100", "100"]]},
	{"id": "team", "label": "Ukuran tim", "opts": [["solo", "Solo"], ["duo", "Duo"], ["squad", "Skuad"]]},
]
const BR_COLORS: Dictionary = {
	"zone": Color(0.92, 0.28, 0.28),
	"loot": Color(0.98, 0.62, 0.12),
	"players": Color(0.18, 0.78, 0.96),
	"team": Color(0.62, 0.45, 0.96),
}
const ZONE_PHASES: Dictionary = {"slow": 5, "normal": 4, "fast": 3}
const ZONE_NAMES: Dictionary = {"slow": "lambat", "normal": "normal", "fast": "cepat"}

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _br_opts: Dictionary = {"zone": "normal", "loot": "normal", "players": "32", "team": "squad"}
var _br_preview: ZonePreview
var _br_preview_note: Label
var _br_swatches: Dictionary = {}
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
		custom_minimum_size = Vector2(0, 170)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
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
		var pad := 14.0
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

		draw_circle(ctr, 6.0, Color(0.05, 0.08, 0.14))
		draw_circle(ctr, 4.0, Color(1.0, 0.80, 0.14))


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var back := UiTheme.btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(142, 48))
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)
	var title := UiTheme.label("BATTLE ROYALE · 32 PEMAIN", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("TANPA MARKAS", UiTheme.COL_ORANGE, Color(1, 1, 1)))
	head.add_child(UiTheme.pill("SUPPLY DROP + NPC", UiTheme.COL_GREEN, Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# Kiri: Preview Zona + 2x2 Grid Foto Arena Estetik (Full Height)
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.05
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(left)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)
	lv.add_child(UiTheme.label("PILIH ARENA & PREVIEW ZONA", 17, UiTheme.COL_GOLD, 6))

	_br_preview = ZonePreview.new()
	_br_preview.size_flags_stretch_ratio = 0.85
	lv.add_child(_br_preview)

	_br_preview_note = UiTheme.label("", 12, UiTheme.COL_MUTED)
	lv.add_child(_br_preview_note)

	var map_grid := GridContainer.new()
	map_grid.columns = 2
	map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_grid.size_flags_stretch_ratio = 1.15
	map_grid.add_theme_constant_override("h_separation", 10)
	map_grid.add_theme_constant_override("v_separation", 10)
	lv.add_child(map_grid)
	for key in MapLoader.list_ids():
		var card := UiTheme.make_map_card(key, func(k: String):
			_state["map"] = k
			state_changed.emit(_state.duplicate())
		, 92.0, true)
		map_grid.add_child(card)
		_br_map_cards[key] = card

	# Kanan: Aturan Main + Pemilih Warna Skuad Besar + Tombol Mulai (Full Height)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 16))
	body.add_child(right)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 12)
	right.add_child(rv)

	rv.add_child(UiTheme.label("ATURAN BATTLE ROYALE", 17, UiTheme.COL_GOLD, 6))
	for rule in BR_RULES:
		rv.add_child(_make_rule_row(String(rule["label"]), String(rule["id"]), rule["opts"]))
	var diff_opts: Array = []
	for k in UiTheme.DIFF_KEYS:
		diff_opts.append([k, String(UiTheme.DIFFS[k]["name"])])
	rv.add_child(_make_rule_row("Level AI", "diff", diff_opts))

	# Panel Pemilih Warna Skuad Besar
	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.13, 0.24, 0.92), 18, UiTheme.COL_OUTLINE, 3, 5, 10))
	rv.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA SKUAD", 14, UiTheme.COL_GOLD, 5))
	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 10)
	cv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size = Vector2(0, 56)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_br_swatches[i] = sw

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(grow)

	var note := UiTheme.label("Tiap ±1 menit muncul lingkaran zona baru di dalam lingkaran lama, lalu badai menyempit mengikutinya · Simpan 2 senjata, peluru bisa habis · Jadilah Skuad Terakhir!", 12, UiTheme.COL_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(note)

	var start := UiTheme.btn("MULAI BATTLE ROYALE ▶", UiTheme.COL_GREEN, 32, Vector2(0, 96))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("br", _br_opts.duplicate()))
	rv.add_child(start)

func _make_rule_row(lbl_txt: String, group: String, opts: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := UiTheme.label(lbl_txt, 15, UiTheme.COL_TEXT, 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(128, 0)
	row.add_child(l)
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 22, UiTheme.COL_OUTLINE, 3, 5, 4))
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
	for k in _br_map_cards.keys():
		var card: PanelContainer = _br_map_cards[k]
		var on: bool = k == map_id
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, UiTheme.COL_GOLD if on else UiTheme.COL_OUTLINE, 5 if on else 3, 8 if on else 5, 5))
	for i in _br_swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_br_swatches[i], pal["main"], int(i) == pc, nm)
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
	var pcount: int = int(_br_opts["players"])
	var tkey: String = String(_br_opts["team"])
	var tsize: int = 1 if tkey == "solo" else (2 if tkey == "duo" else 4)
	var squads: int = maxi(2, int(ceilf(float(pcount) / float(tsize))))
	var tname: String = "pemain solo" if tsize == 1 else ("duo" if tsize == 2 else "skuad")
	_br_preview_note.text = "%s · arena %d×%d · %d pemain (%d %s) · %d fase zona (%s)%s" % [
		String(def["menu"]["name"]), int(MapLoader.BR_HALF * 2.0), int(MapLoader.BR_HALF * 2.0),
		squads * tsize, squads, tname, phases, String(ZONE_NAMES[_br_opts["zone"]]),
		"\nMode 100 pemain berat: disarankan HP menengah ke atas" if pcount >= 64 else ""]
