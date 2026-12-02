extends VBoxContainer
# TankLobby.gd — Sub-lobi premium untuk mode BATTLE TANK (Perang 16 Tank · 4v4v4v4)
# Menampilkan ilustrasi Mini Tank dinamis yang warnanya mengikuti warna divisi pilihan pemain.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ACCENT: Color = Color(0.96, 0.74, 0.2)   # sama dengan accent di ModeRegistry
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

class TankPortrait extends Control:
	var _col: Color = Color(0.14, 0.54, 1.0)
	var _glow: Color = Color(0.35, 0.85, 1.0)
	var _is_commander: bool = false
	var _t: float = 0.0

	func _init(w: int = 128, h: int = 112, is_cmd: bool = false) -> void:
		custom_minimum_size = Vector2(w, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_commander = is_cmd

	func set_team_color_idx(idx: int) -> void:
		var pal: Dictionary = TeamColors.palette(idx)
		_col = pal["main"]
		_glow = pal["glow"]
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.56 + (sin(_t * 3.0) * 2.2 if _is_commander else 0.0)
		# Bayangan bawah tank
		draw_circle(Vector2(cx, cy + 22.0), 34.0, Color(0.02, 0.04, 0.09, 0.45))
		# Rantai roda kiri & kanan (gelap baja)
		var tread_col := Color(0.12, 0.14, 0.18)
		var rim_col := Color(0.32, 0.36, 0.44)
		draw_rect(Rect2(cx - 42.0, cy + 8.0, 84.0, 18.0), tread_col, true)
		draw_rect(Rect2(cx - 42.0, cy + 8.0, 84.0, 18.0), rim_col, false, 2.0)
		for wi in range(5):
			var wx: float = cx - 32.0 + float(wi) * 16.0
			draw_circle(Vector2(wx, cy + 17.0), 5.5, Color(0.24, 0.28, 0.36))
			draw_circle(Vector2(wx, cy + 17.0), 2.2, _glow)
		# Badan armor tank (warna tim)
		var hull := Rect2(cx - 38.0, cy - 10.0, 76.0, 22.0)
		draw_rect(hull, _col, true)
		draw_rect(Rect2(cx - 35.0, cy - 8.0, 70.0, 6.0), _col.lightened(0.25), true)
		draw_rect(hull, Color(0.05, 0.08, 0.14), false, 2.5)
		# Kubah meriam (turret warna tim)
		var tur := Rect2(cx - 21.0, cy - 28.0, 42.0, 20.0)
		draw_rect(tur, _col.darkened(0.08), true)
		draw_rect(Rect2(cx - 18.0, cy - 26.0, 36.0, 5.0), _glow, true)
		draw_rect(tur, Color(0.05, 0.08, 0.14), false, 2.5)
		# Laras meriam panjang menghadap kanan
		var barrel := Rect2(cx + 18.0, cy - 22.0, 34.0, 8.0)
		draw_rect(barrel, _col.darkened(0.25), true)
		draw_rect(barrel, Color(0.05, 0.08, 0.14), false, 2.0)
		draw_rect(Rect2(cx + 48.0, cy - 24.0, 6.0, 12.0), Color(1.0, 0.80, 0.18), true)
		# Bintang emas komandan di kubah
		if _is_commander:
			draw_circle(Vector2(cx, cy - 17.0), 6.0, Color(1.0, 0.84, 0.18))
			draw_circle(Vector2(cx, cy - 17.0), 3.0, Color(1.0, 0.98, 0.82))

var _slots: Array = [
	{"name": "KAMU", "status": "Komandan Tank", "is_ai": false},
	{"name": "TANK 1", "status": "AI · Penyerang Meriam", "is_ai": true},
	{"name": "TANK 2", "status": "AI · Flanker Armor", "is_ai": true},
	{"name": "TANK 3", "status": "AI · Pemburu Core", "is_ai": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _sub_rule: String = "duel20"   # "duel20" | "duel30" | "siege"
var _slot_avatars: Array = []
var _team_title: Label = null
var _stage_frame: PanelContainer = null
var _stage_tex: TextureRect = null
var _swatches: Dictionary = {}
var _map_carousel: SubWidgets.MapCarousel = null
var _diff_btns: Dictionary = {}
var _rule_btns: Dictionary = {}

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var _hdr_right: Array = [LobbyKit.pill("4v4v4v4 TANK", Color(0.40, 0.48, 0.20), Color(1, 1, 1)), LobbyKit.pill("REPAIR & OVERDRIVE", Color(0.84, 0.50, 0.10), Color(1, 1, 1))]
	var head := LobbyKit.sub_header("tank", "BATTLE TANK · 16 TANKS", 28, _hdr_right, func(): back_requested.emit())
	add_child(head)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := LobbyKit.hud_panel("DIVISI TANK · 4 MINI TANK", ACCENT)
	left.size_flags_stretch_ratio = 1.06
	body.add_child(left)
	left.body.add_child(_build_squad_col())

	var right := LobbyKit.hud_panel("MEDAN PERANG TANK", ACCENT)
	right.size_flags_stretch_ratio = 1.18
	body.add_child(right)
	right.body.add_child(_build_config_col())

func _build_config_col() -> Control:
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 10)
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_child(UiTheme.label("PILIH MEDAN PERANG TANK", 18, UiTheme.COL_GOLD, 6))

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids(), 250.0)
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	var rbar := HBoxContainer.new()
	rbar.alignment = BoxContainer.ALIGNMENT_CENTER
	rbar.add_theme_constant_override("separation", 10)
	rcol.add_child(rbar)
	rbar.add_child(UiTheme.label("MODE MENANG:", 14, UiTheme.COL_GOLD, 5))
	var rseg := PanelContainer.new()
	rseg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rseg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.03, 0.08, 0.19, 0.72), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	rbar.add_child(rseg)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 6)
	rseg.add_child(rrow)
	for pair in [["duel20", "Duel 20"], ["duel30", "Duel 30"], ["siege", "Siege Markas"]]:
		var rk: String = String(pair[0])
		var b := Button.new()
		b.text = String(pair[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(84, 40)
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(func():
			_sub_rule = rk
			_refresh_rule_btns()
		)
		rrow.add_child(b)
		_rule_btns[rk] = b

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("LEVEL AI:", 15, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.03, 0.08, 0.19, 0.72), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	diff_bar.add_child(seg)
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	seg.add_child(drow)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(84, 40)
		b.add_theme_font_size_override("font_size", 15)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		drow.add_child(b)
		_diff_btns[key] = b

	var start := LobbyKit.cta("🛡 START BATTLE TANK »", Color(0.92, 0.70, 0.14), 68.0, 25)
	if ResourceLoader.exists("res://assets/ui/btn_tank_start.png"):
		var t_sbt := StyleBoxTexture.new()
		var t_tex := load("res://assets/ui/btn_tank_start.png") as Texture2D
		t_sbt.texture = t_tex
		t_sbt.content_margin_left = 24.0
		t_sbt.content_margin_right = 24.0
		t_sbt.content_margin_top = 8.0
		t_sbt.content_margin_bottom = 8.0
		var t_hov := t_sbt.duplicate() as StyleBoxTexture
		t_hov.modulate_color = Color(1.15, 1.15, 1.15, 1.0)
		var t_prs := t_sbt.duplicate() as StyleBoxTexture
		t_prs.modulate_color = Color(0.85, 0.85, 0.85, 1.0)
		start.add_theme_stylebox_override("normal", t_sbt)
		start.add_theme_stylebox_override("hover", t_hov)
		start.add_theme_stylebox_override("pressed", t_prs)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func():
		var opts: Dictionary = {"rule": "siege", "target": 20} if _sub_rule == "siege" else {"rule": "duel", "target": 30 if _sub_rule == "duel30" else 20}
		start_mode_requested.emit("tank", opts)
	)
	rcol.add_child(start)
	return rcol

func _refresh_rule_btns() -> void:
	for rk in _rule_btns.keys():
		UiTheme.style_segment(_rule_btns[rk], String(rk) == _sub_rule, Color(0.86, 0.66, 0.18))

func _build_squad_col() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	col.add_child(top_bar)
	_team_title = UiTheme.label("DIVISI TANK · 4 MINI TANK", 19, UiTheme.COL_TEXT, 6)
	_team_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_team_title)
	top_bar.add_child(UiTheme.pill("AUTO-RELOAD", Color(0.24, 0.64, 0.36), Color(1, 1, 1)))

	_stage_frame = PanelContainer.new()
	_stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_frame.custom_minimum_size = Vector2(0, 210)
	_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, ACCENT, 2, 0.55, 2))
	col.add_child(_stage_frame)
	var art_clip := PanelContainer.new()
	art_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	art_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.04, 0.08, 0.18, 1.0)
	csb.set_corner_radius_all(12)
	art_clip.add_theme_stylebox_override("panel", csb)
	_stage_frame.add_child(art_clip)
	_stage_tex = TextureRect.new()
	_stage_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_stage_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_clip.add_child(_stage_tex)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	_slot_avatars.clear()
	for s in _slots:
		var is_me: bool = not bool(s["is_ai"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.04, 0.09, 0.20, 0.88), 12, UiTheme.COL_GOLD if is_me else Color(0.22, 0.78, 1.0, 0.65), 2, 4, 6))
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)
		v.add_child(UiTheme.label(String(s["name"]), 13, UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT, 4))
		var st := UiTheme.label(String(s["status"]), 10, UiTheme.COL_MUTED)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(st)
		grid.add_child(card)

	var color_box := PanelContainer.new()
	color_box.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.025, 0.065, 0.165, 0.70), 18, Color(0.14, 0.84, 1.0, 0.78), 2, 4, 10))
	col.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA DIVISI TANK", 15, UiTheme.COL_GOLD, 5))
	var sw := HBoxContainer.new()
	sw.add_theme_constant_override("separation", 8)
	cv.add_child(sw)
	for i in range(TeamColors.NAMES.size()):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_size_override("font_size", 14)
		var idx_cap: int = i
		b.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		sw.add_child(b)
		_swatches[i] = b

	col.add_child(UiTheme.label("Semua 16 unit langsung turun pakai Mini Tank! Tank tetap bisa hancur & respawn lagi pakai tank baru. Ambil Repair Drop & Golden Overdrive!", 12, UiTheme.COL_MUTED))
	return col

func _make_slot_card(s: Dictionary) -> PanelContainer:
	var is_me: bool = not bool(s["is_ai"])
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", LobbyKit.box(UiTheme.COL_CARD, 18, UiTheme.COL_GOLD if is_me else UiTheme.COL_OUTLINE, 4 if is_me else 3, 7, 8))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var av := TankPortrait.new(128, 108, is_me)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	_slot_avatars.append(av)
	v.add_child(UiTheme.label(String(s["name"]), 16, UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT, 5))
	var st := UiTheme.label(String(s["status"]), 12, UiTheme.COL_MUTED)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	return card

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = int(_state.get("pc", 0))
	var pp: Dictionary = TeamColors.palette(pc)
	if _team_title != null:
		_team_title.text = "TIM %s · BATTLE TANK" % TeamColors.color_name(pc).to_upper()
		_team_title.add_theme_color_override("font_color", Color(pp["glow"]).lightened(0.6))
	if _stage_tex != null:
		var tp: String = "res://assets/sub/stage_tank.jpg" if ResourceLoader.exists("res://assets/sub/stage_tank.jpg") else ("res://assets/squad/squad_%d.jpg" % clampi(pc, 0, 3))
		if ResourceLoader.exists(tp):
			_stage_tex.texture = load(tp) as Texture2D
	if _stage_frame != null:
		_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, pp["glow"], 2, 0.55, 2))
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc, String(TeamColors.NAMES[int(i)]).to_upper())
	var cur_map: String = String(_state.get("map", MapLoader.DEFAULT_ID))
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], String(k) == String(_state.get("diff", "normal")), UiTheme.DIFFS[k]["col"])
	_refresh_rule_btns()
