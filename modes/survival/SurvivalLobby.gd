extends VBoxContainer
# Lobi terisolasi untuk mode SURVIVAL WAVE (Co-op Defense + Sistem Rank Permanen).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

const SAVE_PATH: String = "user://cup_progress.json"

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _avatar: UiTheme.BuddyPortrait
var _rank_pill: Label
var _record_lbl: Label
var _swatches: Dictionary = {}
var _map_cards: Dictionary = {}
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
	var title := UiTheme.label("SURVIVAL WAVE · RANKED", 30, UiTheme.COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("CO-OP 4 SKUAD", UiTheme.COL_ORANGE, Color(1, 1, 1)))
	head.add_child(UiTheme.pill("BOSS TIAP 3 WAVE", Color(0.76, 0.18, 0.26), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	add_child(body)

	# Kiri: Profil Rank + Karakter + Warna Tim
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, UiTheme.COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)

	var top_r := HBoxContainer.new()
	top_r.alignment = BoxContainer.ALIGNMENT_CENTER
	top_r.add_theme_constant_override("separation", 10)
	lv.add_child(top_r)
	top_r.add_child(UiTheme.label("PERINGKAT KAMU:", 15, UiTheme.COL_MUTED, 4))
	_rank_pill = UiTheme.pill("BRONZE", Color(0.82, 0.48, 0.24), Color(1, 1, 1))
	top_r.add_child(_rank_pill)

	_avatar = UiTheme.BuddyPortrait.new(172, 188, true, false)
	_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(_avatar)

	_record_lbl = UiTheme.label("Rekor Terbaik: Wave 0 · Skor 0", 14, UiTheme.COL_GOLD, 4)
	lv.add_child(_record_lbl)

	var color_bar := HBoxContainer.new()
	color_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	color_bar.add_theme_constant_override("separation", 10)
	lv.add_child(color_bar)
	color_bar.add_child(UiTheme.label("WARNA SKUAD:", 13, UiTheme.COL_MUTED, 4))
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(44, 44)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_swatches[i] = sw

	lv.add_child(UiTheme.label("Capai Wave 3/6/9/12 untuk naik Silver → Gold → Diamond → Cup Master!", 12, UiTheme.COL_MUTED))

	# Kanan: Pilih Arena + Level AI + Mulai
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	right.add_child(UiTheme.label("PILIH ARENA BERTAHAN", 15, UiTheme.COL_GOLD, 5))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	right.add_child(map_row)
	for key in MapLoader.list_ids():
		var card := UiTheme.make_map_card(key, func(k: String):
			_state["map"] = k
			state_changed.emit(_state.duplicate())
		)
		map_row.add_child(card)
		_map_cards[key] = card

	right.add_child(UiTheme.label("TINGKAT KESULITAN WAVE", 15, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seg.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.07, 0.11, 0.20), 24, UiTheme.COL_OUTLINE, 3, 5, 5))
	right.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(114, 44)
		b.add_theme_font_size_override("font_size", 17)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var tip := UiTheme.label("Lindungi Inti Piala di tengah bersama 3 rekan AI! Kumpulkan orb energi dari musuh untuk heal & rapid fire.", 13, UiTheme.COL_TEXT, 4)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(tip)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := UiTheme.btn("MULAI SURVIVAL ▶", UiTheme.COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func(): start_mode_requested.emit("survival", {}))
	right.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	if _avatar == null:
		return
	var pc: int = int(_state["pc"])
	_avatar.set_team_color_idx(pc)
	var prog: Dictionary = load_progress()
	var bw: int = int(prog.get("best_wave", 0))
	var bs: int = int(prog.get("best_score", 0))
	var rk: Dictionary = rank_for_wave(bw)
	_rank_pill.text = String(rk["name"])
	var rsb := UiTheme.comic_box(rk["col"], 14, UiTheme.COL_OUTLINE, 3, 4)
	rsb.content_margin_left = 12
	rsb.content_margin_right = 12
	rsb.content_margin_top = 5
	rsb.content_margin_bottom = 5
	_rank_pill.add_theme_stylebox_override("normal", rsb)
	_record_lbl.text = "Rekor Terbaik: Wave %d · Skor %d" % [bw, bs]

	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc)
	for k in _map_cards.keys():
		var card: PanelContainer = _map_cards[k]
		var on: bool = k == String(_state["map"])
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_CARD_ON if on else UiTheme.COL_CARD, 16, UiTheme.COL_GOLD if on else UiTheme.COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])
