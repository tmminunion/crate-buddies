extends VBoxContainer
# Lobi terisolasi untuk mode SURVIVAL WAVE (Co-op Defense + Sistem Rank Permanen · Full-Screen).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ACCENT: Color = Color(1.0, 0.78, 0.18)   # sama dengan accent di ModeRegistry
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

const SAVE_PATH: String = "user://cup_progress.json"

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _stage_frame: PanelContainer = null
var _stage_tex: TextureRect = null
var _stage_badge: Label = null
var _rank_pill: Label
var _record_lbl: Label
var _swatches: Dictionary = {}
var _map_carousel: SubWidgets.MapCarousel = null
var _diff_btns: Dictionary = {}

static func rank_for_wave(w: int) -> Dictionary:
	if w >= 12:
		return {"name": "CUP MASTER", "col": Color(0.95, 0.30, 1.0)}
	elif w >= 9:
		return {"name": "DIAMOND", "col": Color(0.20, 0.88, 1.0)}
	elif w >= 6:
		return {"name": "GOLD", "col": Color(1.0, 0.80, 0.14)}
	elif w >= 3:
		return {"name": "SILVER", "col": Color(0.76, 0.82, 0.90)}
	return {"name": "BRONZE", "col": Color(0.82, 0.48, 0.24)}

static func load_progress() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {"best_wave": 0, "best_score": 0, "cup_trophies": 0}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {"best_wave": 0, "best_score": 0, "cup_trophies": 0}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {"best_wave": 0, "best_score": 0, "cup_trophies": 0}

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var _hdr_right: Array = [LobbyKit.pill("CO-OP 4 SKUAD", UiTheme.COL_ORANGE, Color(1, 1, 1)), LobbyKit.pill("BOSS TIAP 3 WAVE", Color(0.76, 0.18, 0.26), Color(1, 1, 1))]
	var head := LobbyKit.sub_header("survival", "SURVIVAL WAVE · CO-OP", 28, _hdr_right, func(): back_requested.emit())
	add_child(head)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# Kiri: Profil Rank + Karakter + Pemilih Warna Besar (Full Height)
	var left := LobbyKit.hud_panel("SURVIVOR & RANK", ACCENT)
	left.size_flags_stretch_ratio = 0.95
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 10)
	left.body.add_child(lv)

	var top_r := HBoxContainer.new()
	top_r.alignment = BoxContainer.ALIGNMENT_CENTER
	top_r.add_theme_constant_override("separation", 10)
	lv.add_child(top_r)
	top_r.add_child(UiTheme.label("PERINGKAT KAMU:", 16, UiTheme.COL_MUTED, 4))
	_rank_pill = UiTheme.pill("BRONZE", Color(0.82, 0.48, 0.24), Color(1, 1, 1))
	top_r.add_child(_rank_pill)

	_stage_frame = PanelContainer.new()
	_stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_frame.custom_minimum_size = Vector2(0, 200)
	_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, ACCENT, 2, 0.45, 2))
	lv.add_child(_stage_frame)
	var sv_clip := PanelContainer.new()
	sv_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	sv_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sv_csb := StyleBoxFlat.new()
	sv_csb.bg_color = Color(0.04, 0.08, 0.18, 1.0)
	sv_csb.set_corner_radius_all(12)
	sv_clip.add_theme_stylebox_override("panel", sv_csb)
	_stage_frame.add_child(sv_clip)
	_stage_tex = TextureRect.new()
	_stage_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_stage_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv_clip.add_child(_stage_tex)
	var sv_bar := PanelContainer.new()
	sv_bar.anchor_left = 0.0; sv_bar.anchor_right = 1.0; sv_bar.anchor_top = 1.0; sv_bar.anchor_bottom = 1.0
	sv_bar.offset_top = -34; sv_bar.offset_bottom = 0
	sv_bar.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.02, 0.06, 0.14, 0.84), 0, Color(0, 0, 0, 0), 0, 0, 4))
	sv_clip.add_child(sv_bar)
	_stage_badge = UiTheme.label("CO-OP 4 SKUAD · TIM BIRU", 14, UiTheme.COL_GOLD, 5)
	sv_bar.add_child(_stage_badge)

	_record_lbl = UiTheme.label("Rekor Terbaik: Wave 0 · Skor 0", 15, UiTheme.COL_GOLD, 4)
	lv.add_child(_record_lbl)

	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.025, 0.065, 0.165, 0.70), 18, Color(0.14, 0.84, 1.0, 0.78), 2, 4, 10))
	lv.add_child(color_box)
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
		sw.custom_minimum_size = Vector2(0, 72)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_swatches[i] = sw

	lv.add_child(UiTheme.label("Capai Wave 3/6/9/12 untuk naik Silver → Gold → Diamond → Cup Master!", 12, UiTheme.COL_MUTED))

	# Kanan: 2x2 Grid Foto Arena + Level AI + Mulai (Full Height)
	var right := LobbyKit.hud_panel("PILIH ARENA BERTAHAN", ACCENT)
	right.size_flags_stretch_ratio = 1.05
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 12)
	right.body.add_child(rcol)

	rcol.add_child(UiTheme.label("PILIH ARENA BERTAHAN", 18, UiTheme.COL_GOLD, 6))
	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids())
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 12)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("LEVEL WAVE:", 16, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.03, 0.08, 0.19, 0.72), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 46)
		b.add_theme_font_size_override("font_size", 18)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var start := LobbyKit.cta("⚡ START SURVIVAL WAVE »", Color(0.94, 0.28, 0.34), 76.0, 25)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): start_mode_requested.emit("survival", {}))
	rcol.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _stage_tex == null:
		return
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	var stage_path: String = "res://assets/sub/stage_survival.jpg" if ResourceLoader.exists("res://assets/sub/stage_survival.jpg") else ("res://assets/squad/squad_%d.jpg" % clampi(pc, 0, 3))
	if ResourceLoader.exists(stage_path):
		_stage_tex.texture = load(stage_path) as Texture2D
	if _stage_frame != null:
		_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, pp["glow"], 2, 0.55, 2))
	if _stage_badge != null:
		_stage_badge.text = "CO-OP 4 SKUAD · TIM %s" % TeamColors.color_name(pc).to_upper()
		_stage_badge.add_theme_color_override("font_color", Color(pp["glow"]).lightened(0.55))
	var prog: Dictionary = load_progress()
	var bw: int = int(prog.get("best_wave", 0))
	var bs: int = int(prog.get("best_score", 0))
	var rk: Dictionary = rank_for_wave(bw)
	_rank_pill.text = String(rk["name"])
	var rsb := LobbyKit.box(rk["col"], 14, UiTheme.COL_OUTLINE, 3, 4)
	rsb.content_margin_left = 12
	rsb.content_margin_right = 12
	rsb.content_margin_top = 5
	rsb.content_margin_bottom = 5
	_rank_pill.add_theme_stylebox_override("normal", rsb)
	_record_lbl.text = "Rekor Terbaik: Wave %d · Skor %d" % [bw, bs]

	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc, nm)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])
