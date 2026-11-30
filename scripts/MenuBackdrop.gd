extends ColorRect
# MenuBackdrop.gd — Latar layar penuh untuk Main Menu & Sub-Lobi.
# - Main Menu memakai `res://assets/menu_bg.jpg` dengan Top-Anchored Cover (logo & mahkota utuh 100%).
# - Sub-Lobi memakai `res://assets/submenu_bg.jpg` (jika tersedia) dengan Center Cover agar ruang
#   tengah gelap & lantai futuristik menyatu mulus dengan panel sub-menu; fallback ke menu_bg redup.

var _home_tex: Texture2D = null
var _sub_tex: Texture2D = null
var _in_sub_lobby: bool = false

func _ready() -> void:
	color = Color(0.015, 0.035, 0.11, 1.0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("menu_backdrop")

	if ResourceLoader.exists("res://assets/menu_bg.jpg"):
		_home_tex = load("res://assets/menu_bg.jpg")
	if ResourceLoader.exists("res://assets/submenu_bg.jpg"):
		_sub_tex = load("res://assets/submenu_bg.jpg")
	resized.connect(queue_redraw)
	queue_redraw()

func set_sub_dim(in_sub_lobby: bool) -> void:
	_in_sub_lobby = in_sub_lobby
	queue_redraw()

func _draw() -> void:
	var vp: Vector2 = size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var use_sub_art: bool = (_in_sub_lobby and _sub_tex != null)
	var tex: Texture2D = _sub_tex if use_sub_art else _home_tex
	if tex != null:
		var ts: Vector2 = tex.get_size()
		if ts.x > 0.0 and ts.y > 0.0:
			var vp_aspect: float = vp.x / vp.y
			var tex_aspect: float = ts.x / ts.y
			var draw_pos := Vector2.ZERO
			var draw_size := vp
			if vp_aspect > tex_aspect:
				draw_size = Vector2(vp.x, vp.x / tex_aspect)
				# Main menu: rata atas (y=0) agar logo/mahkota utuh; Sub-lobi: center vertikal agar panggung & lantai seimbang
				draw_pos = Vector2(0.0, (vp.y - draw_size.y) * 0.5 if use_sub_art else 0.0)
			else:
				draw_size = Vector2(vp.y * tex_aspect, vp.y)
				draw_pos = Vector2((vp.x - draw_size.x) * 0.5, 0.0)
			draw_texture_rect(tex, Rect2(draw_pos, draw_size), false)
	var veil_alpha: float = 0.15 if use_sub_art else (0.64 if _in_sub_lobby else 0.12)
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.015, 0.035, 0.10, veil_alpha))
