extends RefCounted
# SubLobbyWidgets.gd — Komponen futuristik bersama (MapCarousel & SquadStage) untuk seluruh Sub-Lobi Mode.

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")

static func _round_nav_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(42, 42)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Color(0.75, 0.96, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	var sb := UiTheme.comic_box(Color(0.03, 0.10, 0.24, 0.88), 21, Color(0.16, 0.86, 1.0, 0.95), 2, 2)
	sb.shadow_color = Color(0.12, 0.82, 1.0, 0.55)
	sb.shadow_size = 12
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.08, 0.24, 0.48, 0.96)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	return b

# ---------------------------------------------------------------- SWIPEABLE FUTURISTIC MAP CAROUSEL
class MapCarousel extends VBoxContainer:
	signal map_selected(map_id: String)
	var _keys: Array = []
	var _idx: int = 0
	var _slots: Array = []
	var _dots: Array = []
	var _drag_x: float = 0.0
	var _dragging: bool = false
	var _card_h: float = 330.0

	func _init(map_keys: Array, card_h: float = 330.0) -> void:
		_card_h = card_h
		_keys = map_keys.duplicate()
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER   # kartu peta tidak melar ke atas-bawah (lebih kotak)
		add_theme_constant_override("separation", 8)
		_build()

	func _build() -> void:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		add_child(row)

		var prev_b := LobbyKit.nav_btn("◀", Vector2(44, 64))
		prev_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		prev_b.pressed.connect(func(): _step(-1))
		row.add_child(prev_b)

		var stage := HBoxContainer.new()
		stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
			wrap.custom_minimum_size = Vector2(0, _card_h)
			wrap.add_theme_constant_override("margin_top", 0 if is_center else 22)
			wrap.add_theme_constant_override("margin_bottom", 0 if is_center else 22)
			stage.add_child(wrap)

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", LobbyKit.neon_box(
				Color(0.04, 0.10, 0.24, 0.96), 16,
				UiTheme.COL_GOLD if is_center else Color(LobbyKit.mode_accent.r, LobbyKit.mode_accent.g, LobbyKit.mode_accent.b, 0.72),
				4 if is_center else 2, 0.85 if is_center else 0.3, 4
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

		var next_b := LobbyKit.nav_btn("▶", Vector2(44, 64))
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
	var _slot_labels: Array = []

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

		var prev_c := LobbyKit.nav_btn("◀", Vector2(40, 60))
		prev_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		prev_c.pressed.connect(func(): _pick((_pc - 1 + TeamColors.NAMES.size()) % TeamColors.NAMES.size()))
		stage_row.add_child(prev_c)

		_stage_panel = PanelContainer.new()
		_stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_stage_panel.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.22, 0.94), 16, Color(0.14, 0.84, 1.0, 0.90), 3, 0.5, 4))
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

		var next_c := LobbyKit.nav_btn("▶", Vector2(40, 60))
		next_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		next_c.pressed.connect(func(): _pick((_pc + 1) % TeamColors.NAMES.size()))
		stage_row.add_child(next_c)

		# 4 label nama pemain / BOT AI di bawah karakter skuad
		var name_mc := MarginContainer.new()
		name_mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_mc.add_theme_constant_override("margin_left", 52)
		name_mc.add_theme_constant_override("margin_right", 52)
		add_child(name_mc)
		var name_row := HBoxContainer.new()
		name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_theme_constant_override("separation", 8)
		name_mc.add_child(name_row)
		_slot_labels.clear()
		for si in range(4):
			var np := PanelContainer.new()
			np.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var nsb := StyleBoxFlat.new()
			nsb.bg_color = Color(0.06, 0.14, 0.30, 0.95) if si != 0 else Color(0.20, 0.15, 0.03, 0.95)
			nsb.border_color = UiTheme.COL_GOLD if si == 0 else Color(0.30, 0.84, 1.0, 0.85)
			nsb.set_border_width_all(2)
			nsb.set_corner_radius_all(10)
			nsb.shadow_color = Color(nsb.border_color.r, nsb.border_color.g, nsb.border_color.b, 0.35)
			nsb.shadow_size = 6
			nsb.content_margin_left = 4; nsb.content_margin_right = 4
			nsb.content_margin_top = 4; nsb.content_margin_bottom = 4
			np.add_theme_stylebox_override("panel", nsb)
			var nl := UiTheme.label("★ KAMU" if si == 0 else "BOT AI", 15, Color(1.0, 0.88, 0.30) if si == 0 else Color(0.86, 0.96, 1.0), 5)
			nl.clip_text = true
			np.add_child(nl)
			name_row.add_child(np)
			_slot_labels.append({"panel": np, "lbl": nl})

		# Panel pemilih warna tim futuristik
		var color_box := PanelContainer.new()
		color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		color_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.04, 0.10, 0.24, 0.92), 16, Color(0.14, 0.78, 1.0, 0.65), 2, 0.25, 10))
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
			sw.custom_minimum_size = Vector2(0, 72)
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
			_stage_panel.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.22, 0.94), 16, pal["glow"], 3, 0.6, 4))
		for i in _swatches.keys():
			var ip: Dictionary = TeamColors.palette(int(i))
			var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
			LobbyKit.style_swatch(_swatches[i], ip["main"], int(i) == _pc, nm)

	func set_slot_labels(entries: Array) -> void:
		for i in range(mini(4, _slot_labels.size())):
			var info: Dictionary = entries[i] if i < entries.size() else {"text": "BOT AI", "kind": "bot"}
			var kind: String = String(info.get("kind", "bot"))
			var txt: String = String(info.get("text", "BOT AI"))
			var lbl: Label = _slot_labels[i]["lbl"]
			var pnl: PanelContainer = _slot_labels[i]["panel"]
			lbl.text = txt
			var col: Color = UiTheme.COL_GOLD if kind == "you" else (Color(0.24, 0.96, 0.56) if kind == "human" else Color(0.66, 0.84, 0.98))
			lbl.add_theme_color_override("font_color", col)
			var nsb := StyleBoxFlat.new()
			nsb.bg_color = Color(0.03, 0.08, 0.20, 0.85)
			nsb.border_color = col if kind != "bot" else Color(0.16, 0.72, 0.96, 0.45)
			nsb.set_border_width_all(2 if kind != "bot" else 1)
			nsb.set_corner_radius_all(8)
			nsb.content_margin_left = 4; nsb.content_margin_right = 4
			nsb.content_margin_top = 3; nsb.content_margin_bottom = 3
			pnl.add_theme_stylebox_override("panel", nsb)
