extends VBoxContainer
# Menu utama & lobi bergaya Vector Cartoon Game:
#   - Beranda: profil + pratinjau KARAKTER 3D ASLI (buddy.glb) + kartu mode kartun
#   - Lobi   : 4 slot 2v2 dengan KARAKTER 3D ASLI, pilih warna tim (Biru Dongker, Merah, Kuning, Hijau),
#              pilih arena, level AI, dan tombol mulai chunky bergaris tepi tebal.

const TeamColors = preload("res://scripts/TeamColors.gd")
const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")

signal colors_changed(player_idx: int, enemy_idx: int)
signal start_requested(map_key: String, difficulty: String, player_idx: int, enemy_idx: int)

# ---- Palet Vector Cartoon Game ----
const COL_OUTLINE := Color(0.05, 0.08, 0.14, 1.0)
const COL_PANEL := Color(0.11, 0.17, 0.30, 0.98)
const COL_CARD := Color(0.15, 0.23, 0.40, 1.0)
const COL_CARD_ON := Color(0.11, 0.32, 0.56, 1.0)
const COL_CARD_LOCK := Color(0.10, 0.13, 0.21, 0.94)
const COL_TEXT := Color(0.99, 0.99, 1.0)
const COL_MUTED := Color(0.70, 0.80, 0.94)
const COL_GOLD := Color(1.0, 0.80, 0.14)
const COL_ORANGE := Color(1.0, 0.50, 0.12)
const COL_CYAN := Color(0.20, 0.86, 1.0)
const COL_GREEN := Color(0.14, 0.82, 0.44)

const MODES: Array = [
	{"id": "tdm", "name": "TEAM DEATHMATCH", "sub": "2 vs 2  ·  Offline lawan AI", "open": true},
	{"id": "br", "name": "BATTLE ROYALE", "sub": "Terkunci  ·  segera hadir", "open": false},
	{"id": "ranked", "name": "RANKED", "sub": "Terkunci  ·  segera hadir", "open": false},
	{"id": "tournament", "name": "TURNAMEN", "sub": "Terkunci  ·  segera hadir", "open": false},
]
const MAP_KEYS: Array = ["island", "canyon", "factory"]
const MAPS: Dictionary = {
	"island": {"name": "Island", "desc": "Padang hijau", "sky": Color(0.28, 0.68, 0.96), "ground": Color(0.20, 0.68, 0.26)},
	"canyon": {"name": "Canyon", "desc": "Lembah gurun", "sky": Color(0.96, 0.62, 0.36), "ground": Color(0.74, 0.40, 0.22)},
	"factory": {"name": "Factory", "desc": "Pabrik malam", "sky": Color(0.16, 0.25, 0.42), "ground": Color(0.32, 0.36, 0.44)},
}
const DIFF_KEYS: Array = ["easy", "normal", "hard"]
const DIFFS: Dictionary = {
	"easy": {"name": "Easy", "col": Color(0.16, 0.78, 0.44)},
	"normal": {"name": "Normal", "col": Color(0.98, 0.62, 0.12)},
	"hard": {"name": "Hard", "col": Color(0.92, 0.24, 0.24)},
}

var _slots: Array = [
	{"team": 0, "name": "KAMU", "status": "Pemain", "is_ai": false},
	{"team": 0, "name": "REKAN", "status": "AI · slot terbuka", "is_ai": true},
	{"team": 1, "name": "BOT 1", "status": "AI", "is_ai": true},
	{"team": 1, "name": "BOT 2", "status": "AI", "is_ai": true},
]

var _map: String = "island"
var _diff: String = "normal"
var _pc: int = 0   # Biru Dongker default
var _ec: int = 1   # Merah default

var _home: Control
var _lobby: Control
var _hint: Label
var _home_avatar: Buddy3DView
var _home_color_label: Label
var _slot_avatars: Array = []     # {"avatar": Buddy3DView, "team": int}
var _team_titles: Array = [null, null]
var _swatches: Array = [{}, {}]   # [team] -> {idx: Button}
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}


# ---------------------------------------------------------------- Pratinjau Karakter 3D Asli (buddy.glb)
class Buddy3DView extends SubViewportContainer:
	var _vp: SubViewport
	var _pivot: Node3D
	var _model: Node3D
	var _pedestal_ring: MeshInstance3D
	var _spin_mode: bool = false
	var _base_yaw: float = 0.0
	var _t: float = 0.0

	func _init(w: int = 110, h: int = 132, spin_hero: bool = false, facing_yaw: float = 0.28) -> void:
		custom_minimum_size = Vector2(w, h)
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_spin_mode = spin_hero
		_base_yaw = facing_yaw

		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.size = Vector2i(w, h)
		_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(_vp)

		var stage := Node3D.new()
		_vp.add_child(stage)

		# Studio lighting khusus pratinjau lobi agar tembaga & biru dongker terlihat tajam
		var wenv := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.86, 0.90, 0.98)
		env.ambient_light_energy = 0.78
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.05
		wenv.environment = env
		stage.add_child(wenv)

		var key_light := DirectionalLight3D.new()
		key_light.rotation_degrees = Vector3(-32, 32, 0)
		key_light.light_energy = 1.15
		key_light.light_color = Color(1.0, 0.96, 0.90)
		stage.add_child(key_light)

		var rim_light := DirectionalLight3D.new()
		rim_light.rotation_degrees = Vector3(-22, -145, 0)
		rim_light.light_energy = 0.55
		rim_light.light_color = Color(0.55, 0.80, 1.0)
		stage.add_child(rim_light)

		# Kamera telefoto mengarah ke depan model (-Z di Godot -> kamera di -Z menghadap +Z)
		var cam := Camera3D.new()
		cam.fov = 32.0
		cam.position = Vector3(0.0, 1.55, -5.2)
		cam.look_at(Vector3(0.0, 1.12, 0.0), Vector3.UP)
		stage.add_child(cam)

		# Panggung bulat kecil di bawah kaki
		_pedestal_ring = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.88
		disc.bottom_radius = 0.96
		disc.height = 0.08
		_pedestal_ring.mesh = disc
		_pedestal_ring.position = Vector3(0.0, -0.04, 0.0)
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.09, 0.20, 0.50, 0.85)
		dmat.emission_enabled = true
		dmat.emission = Color(0.24, 0.65, 1.0)
		dmat.emission_energy_multiplier = 0.35
		_pedestal_ring.material_override = dmat
		stage.add_child(_pedestal_ring)

		_pivot = Node3D.new()
		_pivot.rotation.y = _base_yaw
		stage.add_child(_pivot)

		if BuddyModel != null:
			_model = BuddyModel.instantiate()
			_pivot.add_child(_model)

	func set_palette(pal: Dictionary) -> void:
		if _model != null:
			_apply_mats(_model, pal["main"], pal["plate"], pal["glow"])
		if _pedestal_ring != null:
			var dmat := _pedestal_ring.material_override as StandardMaterial3D
			if dmat != null:
				dmat.albedo_color = pal["main"]
				dmat.emission = pal["glow"]

	func _apply_mats(node: Node, main_col: Color, plate_col: Color, glow_col: Color) -> void:
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var m := mi.mesh.surface_get_material(s)
					if m == null:
						continue
					var mname := m.resource_name
					if mname.contains("TeamColor"):
						var dup := (m.duplicate() as StandardMaterial3D) if (m is StandardMaterial3D) else StandardMaterial3D.new()
						dup.albedo_color = main_col
						mi.set_surface_override_material(s, dup)
					elif mname.contains("Plate"):
						var dup2 := (m.duplicate() as StandardMaterial3D) if (m is StandardMaterial3D) else StandardMaterial3D.new()
						dup2.albedo_color = plate_col
						mi.set_surface_override_material(s, dup2)
					elif mname.contains("Glow"):
						var dup3 := (m.duplicate() as StandardMaterial3D) if (m is StandardMaterial3D) else StandardMaterial3D.new()
						dup3.albedo_color = glow_col
						dup3.emission_enabled = true
						dup3.emission = glow_col
						dup3.emission_energy_multiplier = 1.4
						mi.set_surface_override_material(s, dup3)
		for child in node.get_children():
			_apply_mats(child, main_col, plate_col, glow_col)

	func _process(delta: float) -> void:
		if not is_visible_in_tree() or _pivot == null:
			return
		_t += delta
		if _spin_mode:
			_pivot.rotation.y = _base_yaw + sin(_t * 1.15) * 0.42
			_pivot.position.y = absf(sin(_t * 2.2)) * 0.05
		else:
			_pivot.rotation.y = _base_yaw + sin(_t * 1.3 + _base_yaw) * 0.16


# ---------------------------------------------------------------- setup
func _ready() -> void:
	_home = _build_home()
	add_child(_home)
	_lobby = _build_lobby()
	add_child(_lobby)
	show_home()

func show_home() -> void:
	_home.visible = true
	_lobby.visible = false
	_hint.text = "Ketuk TEAM DEATHMATCH untuk masuk ke lobi pertempuran!"
	_hint.add_theme_color_override("font_color", COL_MUTED)
	_refresh()

func show_lobby() -> void:
	_home.visible = false
	_lobby.visible = true
	_refresh()


# ---------------------------------------------------------------- Vector Cartoon Helpers
func _comic_box(bg: Color, radius: int, border: Color = COL_OUTLINE, bw: int = 4, bottom_bw: int = 7, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bottom_bw
	sb.shadow_color = Color(0.02, 0.03, 0.08, 0.42)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	if margin > 0:
		sb.set_content_margin_all(margin)
	return sb

func _label(txt: String, fs: int, col: Color, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", COL_OUTLINE)
		l.add_theme_constant_override("outline_size", outline)
	return l

func _btn(txt: String, col: Color, fs: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", COL_OUTLINE)
	b.add_theme_constant_override("outline_size", 6)

	var sb := _comic_box(col, 22, COL_OUTLINE, 4, 8)
	sb.content_margin_bottom = 4
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.10)
	var prs := _comic_box(col.darkened(0.08), 22, COL_OUTLINE, 4, 4)
	prs.content_margin_top = 4
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	return b

func _make_tap(ctrl: Control, cb: Callable) -> void:
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctrl.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			cb.call()
	)

func _ignore_mouse(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)

func _style_segment(btn: Button, selected: bool, col: Color) -> void:
	var sb: StyleBoxFlat
	if selected:
		sb = _comic_box(col, 20, COL_OUTLINE, 3, 5)
	else:
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.04)
		sb.set_corner_radius_all(20)
	var hov := sb.duplicate() as StyleBoxFlat
	if not selected:
		hov.bg_color = Color(1, 1, 1, 0.12)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	var fc := Color(1, 1, 1) if selected else COL_MUTED
	btn.add_theme_color_override("font_color", fc)
	btn.add_theme_color_override("font_hover_color", fc)
	btn.add_theme_color_override("font_pressed_color", fc)
	btn.add_theme_color_override("font_outline_color", COL_OUTLINE)
	btn.add_theme_constant_override("outline_size", 5 if selected else 0)

func _style_swatch(btn: Button, col: Color, selected: bool, taken: bool) -> void:
	var border_col := COL_GOLD if selected else COL_OUTLINE
	var sb := _comic_box(col, 24, border_col, 4 if selected else 3, 6 if selected else 5)
	if selected:
		sb.shadow_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.55)
		sb.shadow_size = 10
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.14)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.text = "★" if selected else ""
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_outline_color", COL_OUTLINE)
	btn.add_theme_constant_override("outline_size", 5)
	btn.modulate.a = 0.45 if taken else 1.0


# ---------------------------------------------------------------- BERANDA (HOME)
func _build_home() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	var title := _label("THE CUP TIP", 50, COL_GOLD, 12)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 5)
	root.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	root.add_child(row)

	# Kiri: Kartu Profil Kartun
	var prof := PanelContainer.new()
	prof.custom_minimum_size = Vector2(246, 0)
	prof.add_theme_stylebox_override("panel", _comic_box(COL_CARD, 22, COL_OUTLINE, 4, 8, 16))
	row.add_child(prof)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	prof.add_child(pv)
	pv.add_child(_pill("PEMAIN AKTIF", COL_CYAN, COL_OUTLINE))
	pv.add_child(_label("Cup Buddy", 26, COL_GOLD, 6))
	pv.add_child(_label("LV. 1 · SQUAD LEADER", 14, COL_TEXT, 4))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	pv.add_child(sp)
	pv.add_child(_pill("OFFLINE · VS AI", COL_GREEN, COL_OUTLINE))
	pv.add_child(_label("Mode online & mabar:\nsegera hadir!", 13, COL_MUTED))

	# Tengah: Karakter 3D Asli (buddy.glb) di atas podium kartun
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 6)
	row.add_child(mid)
	_home_avatar = Buddy3DView.new(250, 290, true, 0.25)
	_home_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(_home_avatar)
	_home_color_label = _pill("TIM: BIRU DONGKER", Color(0.09, 0.20, 0.50), Color(1, 1, 1))
	_home_color_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(_home_color_label)

	# Kanan: Daftar Mode Kartun
	var modes := VBoxContainer.new()
	modes.custom_minimum_size = Vector2(346, 0)
	modes.add_theme_constant_override("separation", 10)
	row.add_child(modes)
	for m in MODES:
		modes.add_child(_make_mode_card(m))

	_hint = _label("", 15, COL_MUTED, 4)
	root.add_child(_hint)
	return root

func _make_mode_card(m: Dictionary) -> Control:
	var is_open: bool = m["open"]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 74)
	if is_open:
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_ON, 20, COL_GOLD, 4, 8, 12))
	else:
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_LOCK, 20, COL_OUTLINE, 3, 6, 12))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var name_l := _label(String(m["name"]), 20, COL_TEXT if is_open else COL_MUTED, 5 if is_open else 0)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(name_l)
	var sub_l := _label(String(m["sub"]), 13, COL_MUTED)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(sub_l)
	var tag := _pill("MAIN ▶" if is_open else "KUNCI", COL_GREEN if is_open else Color(0.18, 0.22, 0.30), Color(1, 1, 1) if is_open else COL_MUTED)
	h.add_child(tag)
	_ignore_mouse(card)
	var mode_name: String = String(m["name"])
	_make_tap(card, func():
		if is_open:
			show_lobby()
		else:
			_hint.text = "%s segera hadir — saat ini fokus ke Team Deathmatch!" % mode_name
			_hint.add_theme_color_override("font_color", COL_GOLD)
	)
	return card


# ---------------------------------------------------------------- LOBI (2 vs 2)
func _build_lobby() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	# Header kartun
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var back := _btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(138, 48))
	back.pressed.connect(show_home)
	head.add_child(back)
	var title := _label("TEAM DEATHMATCH", 34, COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_pill("OFFLINE · AI", COL_GREEN, Color(1, 1, 1)))
	head.add_child(_pill("ONLINE · SEGERA", Color(0.18, 0.22, 0.32), COL_MUTED))

	# Badan Lobi
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	# Kiri: 4 Slot Karakter 3D Asli (2 vs 2) + Pemilih Warna Tim
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(620, 0)
	left.add_theme_stylebox_override("panel", _comic_box(COL_PANEL, 24, COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 8)
	left.add_child(teams)
	teams.add_child(_build_team_col(0))

	# Emblem VS kartun bulat oranye-emas
	var vs_badge := PanelContainer.new()
	vs_badge.custom_minimum_size = Vector2(54, 54)
	vs_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vs_badge.add_theme_stylebox_override("panel", _comic_box(COL_ORANGE, 27, COL_OUTLINE, 4, 6))
	var vs_lbl := _label("VS", 22, Color(1, 1, 1), 6)
	vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_badge.add_child(vs_lbl)
	teams.add_child(vs_badge)

	teams.add_child(_build_team_col(1))

	# Kanan: Pilih Arena, Level AI, Tombol Mulai
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(410, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	right.add_child(_label("PILIH ARENA", 15, COL_GOLD, 5))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	right.add_child(map_row)
	for key in MAP_KEYS:
		var card := _make_map_card(key)
		map_row.add_child(card)
		_map_cards[key] = card

	right.add_child(_label("LEVEL AI LAWAN", 15, COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seg.add_theme_stylebox_override("panel", _comic_box(Color(0.07, 0.11, 0.20), 24, COL_OUTLINE, 3, 5, 5))
	right.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in DIFF_KEYS:
		var b := Button.new()
		b.text = String(DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(114, 44)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func():
			_diff = key
			_refresh()
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := _btn("MULAI PERTANDINGAN ▶", COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func(): start_requested.emit(_map, _diff, _pc, _ec))
	right.add_child(start)
	return root

func _pill(txt: String, bg: Color, fg: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", fg)
	l.add_theme_color_override("font_outline_color", COL_OUTLINE)
	l.add_theme_constant_override("outline_size", 4 if fg.v > 0.8 else 0)
	var sb := _comic_box(bg, 14, COL_OUTLINE, 3, 4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	l.add_theme_stylebox_override("normal", sb)
	return l

func _build_team_col(team: int) -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)

	var t := _label("TIM KAMU" if team == 0 else "TIM LAWAN", 18, COL_TEXT, 6)
	col.add_child(t)
	_team_titles[team] = t

	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 8)
	col.add_child(slots_row)
	for s in _slots:
		if int(s["team"]) == team:
			slots_row.add_child(_make_slot_card(s))

	col.add_child(_label("PILIH WARNA TIM", 13, COL_MUTED, 4))
	var sw_row := HBoxContainer.new()
	sw_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sw_row.add_theme_constant_override("separation", 8)
	col.add_child(sw_row)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(48, 48)
		sw.pressed.connect(func(): _pick_color(team, i))
		sw_row.add_child(sw)
		_swatches[team][i] = sw
	return col

func _make_slot_card(s: Dictionary) -> Control:
	var is_me: bool = not bool(s["is_ai"])
	var team_id: int = int(s["team"])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(128, 0)
	card.add_theme_stylebox_override("panel", _comic_box(COL_CARD, 18, COL_GOLD if is_me else COL_OUTLINE, 4 if is_me else 3, 7, 6))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)

	# Karakter 3D Asli menghadap sedikit ke tengah (tim kiri menghadap kanan, tim kanan menghadap kiri)
	var yaw := 0.34 if team_id == 0 else -0.34
	var av := Buddy3DView.new(112, 132, is_me, yaw)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	v.add_child(_label(String(s["name"]), 15, COL_GOLD if is_me else COL_TEXT, 5))
	var st := _label(String(s["status"]), 11, COL_MUTED)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(108, 28)
	v.add_child(st)
	_slot_avatars.append({"avatar": av, "team": team_id})
	return card

func _make_map_card(key: String) -> Control:
	var info: Dictionary = MAPS[key]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var sky := Panel.new()
	sky.custom_minimum_size = Vector2(0, 28)
	var sky_sb := StyleBoxFlat.new()
	sky_sb.bg_color = info["sky"]
	sky_sb.corner_radius_top_left = 10
	sky_sb.corner_radius_top_right = 10
	sky.add_theme_stylebox_override("panel", sky_sb)
	v.add_child(sky)

	var ground := Panel.new()
	ground.custom_minimum_size = Vector2(0, 24)
	var gr_sb := StyleBoxFlat.new()
	gr_sb.bg_color = info["ground"]
	gr_sb.corner_radius_bottom_left = 10
	gr_sb.corner_radius_bottom_right = 10
	ground.add_theme_stylebox_override("panel", gr_sb)
	v.add_child(ground)

	v.add_child(_label(String(info["name"]), 16, COL_TEXT, 4))
	var d := _label(String(info["desc"]), 11, COL_MUTED)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(d)
	_ignore_mouse(card)
	_make_tap(card, func():
		_map = key
		_refresh()
	)
	return card

func _pick_color(team: int, idx: int) -> void:
	if team == 0:
		_pc = idx
		if _ec == _pc:
			_ec = TeamColors.enemy_for(_pc)
	else:
		_ec = idx
		if _pc == _ec:
			_pc = TeamColors.enemy_for(_ec)
	_refresh()
	colors_changed.emit(_pc, _ec)


# ---------------------------------------------------------------- Sinkronisasi State
func _refresh() -> void:
	if _home_avatar == null:
		return
	var pp: Dictionary = TeamColors.palette(_pc)
	var ep: Dictionary = TeamColors.palette(_ec)
	_home_avatar.set_palette(pp)
	_home_color_label.text = "TIM: " + TeamColors.color_name(_pc).to_upper()
	var hc_sb := _comic_box(pp["main"], 14, COL_OUTLINE, 3, 5)
	hc_sb.content_margin_left = 14
	hc_sb.content_margin_right = 14
	hc_sb.content_margin_top = 5
	hc_sb.content_margin_bottom = 5
	_home_color_label.add_theme_stylebox_override("normal", hc_sb)

	for e in _slot_avatars:
		var av: Buddy3DView = e["avatar"]
		av.set_palette(pp if int(e["team"]) == 0 else ep)
	for team in range(2):
		var tl: Label = _team_titles[team]
		if tl != null:
			var glow_col: Color = pp["glow"] if team == 0 else ep["glow"]
			tl.add_theme_color_override("font_color", glow_col)
		var own_idx: int = _pc if team == 0 else _ec
		var other_idx: int = _ec if team == 0 else _pc
		var sw: Dictionary = _swatches[team]
		for i in sw.keys():
			var pal: Dictionary = TeamColors.palette(int(i))
			_style_swatch(sw[i], pal["main"], int(i) == own_idx, int(i) == other_idx)

	for k in _map_cards.keys():
		var card: PanelContainer = _map_cards[k]
		var on: bool = k == _map
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_ON if on else COL_CARD, 16, COL_GOLD if on else COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for k in _diff_btns.keys():
		_style_segment(_diff_btns[k], k == _diff, DIFFS[k]["col"])
