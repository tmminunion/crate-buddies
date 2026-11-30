extends ColorRect
# MenuBackdrop.gd — Latar layar penuh untuk Main Menu & Sub-Lobi.
# Memakai gambar Cyberpunk Arena (`res://assets/menu_bg.jpg`) dengan Top-Anchored Cover:
# - Rasio layar lebar (HP 19.5:9 / 20:9 / 21:9): skala penuhi lebar & kunci rata ATAS (y = 0),
#   sehingga mahkota + logo THE CUP TIP · GAME MODES utuh 100% tanpa terpotong.
# - Rasio layar tinggi (tablet / 4:3): skala penuhi tinggi & rata tengah horizontal.

var _tex: Texture2D = null
var _veil_alpha: float = 0.12

func _ready() -> void:
	color = Color(0.015, 0.035, 0.11, 1.0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("menu_backdrop")

	var bg_path: String = "res://assets/menu_bg.jpg"
	if ResourceLoader.exists(bg_path):
		_tex = load(bg_path)
	resized.connect(queue_redraw)
	queue_redraw()

func set_sub_dim(in_sub_lobby: bool) -> void:
	_veil_alpha = 0.64 if in_sub_lobby else 0.12
	queue_redraw()

func _draw() -> void:
	var vp: Vector2 = size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	if _tex != null:
		var ts: Vector2 = _tex.get_size()
		if ts.x > 0.0 and ts.y > 0.0:
			var vp_aspect: float = vp.x / vp.y
			var tex_aspect: float = ts.x / ts.y
			var draw_pos := Vector2.ZERO
			var draw_size := vp
			if vp_aspect > tex_aspect:
				# Layar lebih lebar dari 16:9 (HP 20:9 / 21:9): fit lebar, kunci rata ATAS agar logo utuh
				draw_size = Vector2(vp.x, vp.x / tex_aspect)
				draw_pos = Vector2(0.0, 0.0)
			else:
				# Layar sama atau lebih tinggi dari 16:9 (16:9 / tablet): fit tinggi, center horizontal
				draw_size = Vector2(vp.y * tex_aspect, vp.y)
				draw_pos = Vector2((vp.x - draw_size.x) * 0.5, 0.0)
			draw_texture_rect(_tex, Rect2(draw_pos, draw_size), false)
	# Lapisan gelap halus agar kartu mode menyala kontras (dan lebih teduh saat masuk sub-lobi)
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.015, 0.035, 0.10, _veil_alpha))
