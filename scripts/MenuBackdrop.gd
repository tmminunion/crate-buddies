extends ColorRect
# MenuBackdrop.gd — Latar layar penuh untuk Main Menu & Sub-Lobi.
# Memakai gambar Cyberpunk Arena (`res://assets/menu_bg.jpg`) dengan STRETCH_KEEP_ASPECT_COVERED
# agar pas lebar & tinggi (fit width & height) di semua rasio layar perangkat tanpa garis hitam maupun gepeng.

var _bg_tex: TextureRect = null
var _veil: ColorRect = null

func _ready() -> void:
	color = Color(0.015, 0.035, 0.11, 1.0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("menu_backdrop")

	var bg_path: String = "res://assets/menu_bg.jpg"
	if ResourceLoader.exists(bg_path):
		_bg_tex = TextureRect.new()
		_bg_tex.texture = load(bg_path)
		_bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_bg_tex)

	# Lapisan gelap halus agar kartu mode menyala kontras (dan lebih teduh saat masuk sub-lobi)
	_veil = ColorRect.new()
	_veil.color = Color(0.015, 0.035, 0.10, 0.12)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)

func set_sub_dim(in_sub_lobby: bool) -> void:
	if _veil != null:
		_veil.color = Color(0.015, 0.035, 0.10, 0.64 if in_sub_lobby else 0.12)
