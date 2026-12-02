extends Control
## Layar launcher / loading layar penuh.
##  - begin_boot()        : tampil saat game dibuka, selesai sendiri.
##  - begin_match(nama)   : menutup layar sebelum pertandingan dibangun; tahan sampai release().
## Sinyal: covered (layar sudah menutup penuh), finished (mulai memudar keluar).

signal covered
signal finished

const Loc = preload("res://scripts/Loc.gd")
const COL_GOLD := Color(1.0, 0.78, 0.14)
const COL_MUTED := Color(0.62, 0.72, 0.86)
const COL_TEXT := Color(0.96, 0.98, 1.0)

const TIPS: Array[String] = [
	"Susun 4 peti di Stacking Pad untuk merakit Mini Tank.",
	"Golden Crate bernilai 2x di Stacking Pad dan memulihkan 30 HP.",
	"Bazooka punya splash damage: bidik kerumunan musuh.",
	"Peti bisa diangkat, ditaruh, dan dilempar.",
	"Beri perintah ke AI rekan: kumpulkan peti atau menyerang.",
	"Jaga markasmu. Markas hancur berarti kalah.",
]
const STAGES: Array[String] = [
	"Menyiapkan arena",
	"Merakit peti",
	"Mengisi amunisi bazooka",
	"Siap bertempur",
]

var busy: bool = false

var _bar: Control
var _fill: Panel
var _status: Label
var _pct: Label
var _tip: Label
var _logo: TextureRect
var _logo_box: Control

var _t: float = 0.0
var _progress: float = 0.0
var _min_time: float = 2.6
var _hold: bool = false
var _prefix: String = ""
var _closing: bool = false
var _covered_sent: bool = false
var _boot_sync: bool = false
var _boot_max_time: float = 6.0
var _custom_status: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	visible = false
	_build()
	set_process(false)


func _build() -> void:
	# latar: gradasi biru malam
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.10, 0.22, 0.52), Color(0.045, 0.10, 0.27), Color(0.015, 0.035, 0.11)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 8
	gt.height = 256
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var bg := TextureRect.new()
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# cahaya lembut di belakang logo
	var rg := Gradient.new()
	rg.offsets = PackedFloat32Array([0.0, 1.0])
	rg.colors = PackedColorArray([Color(0.30, 0.65, 1.0, 0.55), Color(0.30, 0.65, 1.0, 0.0)])
	var rt := GradientTexture2D.new()
	rt.gradient = rg
	rt.width = 512
	rt.height = 512
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(1.0, 0.5)
	var glow := TextureRect.new()
	glow.texture = rt
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_CENTER)
	glow.offset_left = -520
	glow.offset_right = 520
	glow.offset_top = -470
	glow.offset_bottom = 330
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(v)

	_logo_box = Control.new()
	_logo_box.custom_minimum_size = Vector2(330, 330)
	_logo_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_logo_box)
	# ikon punya sudut hitam solid: potong dengan topeng sudut membulat
	var mask := Panel.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.offset_left = 19
	mask.offset_top = 19
	mask.offset_right = -19
	mask.offset_bottom = -19
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(1, 1, 1, 1)
	msb.set_corner_radius_all(66)
	mask.add_theme_stylebox_override("panel", msb)
	_logo_box.add_child(mask)
	_logo = TextureRect.new()
	_logo.texture = load("res://assets/icon_512.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_logo.offset_left = -19
	_logo.offset_top = -19
	_logo.offset_right = 19
	_logo.offset_bottom = 19
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(_logo)

	# badge versi aplikasi tepat di bawah logo startup (diisi otomatis oleh CI build-apk.yml)
	var ver_name: String = String(ProjectSettings.get_setting("application/config/version", "1.1.0"))
	var ver_code: int = int(ProjectSettings.get_setting("application/config/build_code", 0))
	var ver_txt: String = "v%s · Build %d" % [ver_name, ver_code] if ver_code > 0 else "v%s" % ver_name
	var ver_lbl := Label.new()
	ver_lbl.text = ver_txt
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ver_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver_lbl.add_theme_font_size_override("font_size", 15)
	ver_lbl.add_theme_color_override("font_color", COL_GOLD)
	var vsb := StyleBoxFlat.new()
	vsb.bg_color = Color(0.03, 0.06, 0.14, 0.72)
	vsb.set_corner_radius_all(12)
	vsb.border_color = Color(1.0, 0.78, 0.14, 0.55)
	vsb.set_border_width_all(1)
	vsb.content_margin_left = 14
	vsb.content_margin_right = 14
	vsb.content_margin_top = 3
	vsb.content_margin_bottom = 3
	ver_lbl.add_theme_stylebox_override("normal", vsb)
	v.add_child(ver_lbl)

	# bar loading
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(460, 16)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_bar)
	var track := Panel.new()
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0, 0, 0, 0.45)
	tsb.set_corner_radius_all(8)
	tsb.border_color = Color(1, 1, 1, 0.14)
	tsb.set_border_width_all(1)
	track.add_theme_stylebox_override("panel", tsb)
	_bar.add_child(track)
	_fill = Panel.new()
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = COL_GOLD
	fsb.set_corner_radius_all(8)
	fsb.border_color = Color(1.0, 0.95, 0.7, 0.9)
	fsb.border_width_top = 2
	fsb.shadow_color = Color(1.0, 0.7, 0.1, 0.55)
	fsb.shadow_size = 10
	_fill.add_theme_stylebox_override("panel", fsb)
	_bar.add_child(_fill)

	var info := HBoxContainer.new()
	info.custom_minimum_size = Vector2(460, 0)
	info.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(info)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_color", COL_TEXT)
	info.add_child(_status)
	_pct = Label.new()
	_pct.add_theme_font_size_override("font_size", 16)
	_pct.add_theme_color_override("font_color", COL_GOLD)
	info.add_child(_pct)

	_tip = Label.new()
	_tip.custom_minimum_size = Vector2(460, 0)
	_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.add_theme_font_size_override("font_size", 15)
	_tip.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(_tip)


func begin_boot() -> void:
	_boot_sync = true
	_boot_max_time = 8.0
	_custom_status = "Sinkronisasi ranking, DLC & battle pass..."
	_start("", 1.8, false, true)
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("begin_startup_sync"):
		rc.call("begin_startup_sync")
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_method("begin_startup_sync"):
		dlc.call("begin_startup_sync")


func begin_match(arena_name: String) -> void:
	_boot_sync = false
	_custom_status = ""
	_start(arena_name, 1.1, true, false)


func release() -> void:
	_hold = false


func _start(prefix: String, min_time: float, hold: bool, instant_cover: bool = false) -> void:
	busy = true
	_closing = false
	_covered_sent = false
	_prefix = prefix
	_min_time = min_time
	_hold = hold
	_t = 0.0
	_progress = 0.0
	var ti: int = randi() % 4
	_tip.text = "Tips: " + Loc.t("load.tip%d" % ti, TIPS[ti])
	visible = true
	_update_bar()
	set_process(true)
	if instant_cover:
		modulate.a = 1.0
		_covered_sent = true
		covered.emit()
	else:
		modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 1.0, 0.2)
		tw.tween_callback(func():
			_covered_sent = true
			covered.emit()
		)
	# logo masuk dengan membesar sedikit
	_logo_box.pivot_offset = _logo_box.custom_minimum_size * 0.5
	_logo_box.scale = Vector2(0.84, 0.84)
	create_tween().tween_property(_logo_box, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	# bar naik halus; saat boot sync tunggu server/cache siap (maks _boot_max_time dtk)
	var target: float = minf(1.0, _t / _min_time)
	if _boot_sync:
		var rc: Node = get_node_or_null("/root/RankingClient")
		var rc_done: bool = true
		var rc_counts: Vector2i = Vector2i.ZERO
		var rc_status: String = ""
		if rc != null:
			if rc.has_method("is_startup_sync_done"):
				rc_done = bool(rc.call("is_startup_sync_done"))
			if rc.has_method("get_startup_sync_counts"):
				rc_counts = rc.call("get_startup_sync_counts") as Vector2i
			if rc.has_method("get_startup_sync_status_text"):
				rc_status = String(rc.call("get_startup_sync_status_text"))

		var dlc: Node = get_node_or_null("/root/DlcManager")
		var dlc_done: bool = true
		var dlc_counts: Vector2i = Vector2i.ZERO
		var dlc_status: String = ""
		if dlc != null:
			if dlc.has_method("is_startup_sync_done"):
				dlc_done = bool(dlc.call("is_startup_sync_done"))
			if dlc.has_method("get_startup_sync_counts"):
				dlc_counts = dlc.call("get_startup_sync_counts") as Vector2i
			if dlc.has_method("get_startup_sync_status_text"):
				dlc_status = String(dlc.call("get_startup_sync_status_text"))

		var sa: Node = get_node_or_null("/root/SponsorAds")
		var sa_done: bool = true
		var sa_counts: Vector2i = Vector2i.ZERO
		var sa_status: String = ""
		if sa != null:
			if sa.has_method("is_initial_sync_done"):
				sa_done = bool(sa.call("is_initial_sync_done"))
			if sa.has_method("get_sync_counts"):
				sa_counts = sa.call("get_sync_counts") as Vector2i
			if sa.has_method("get_sync_status_text"):
				sa_status = String(sa.call("get_sync_status_text"))

		var all_done: bool = rc_done and dlc_done and sa_done
		var sync_ratio: float = 1.0
		if not all_done:
			var sa_total: int = sa_counts.y if sa_counts.y > 0 else (0 if sa_done else 1)
			var total_done: int = rc_counts.x + dlc_counts.x + sa_counts.x
			var total_steps: int = maxi(1, rc_counts.y + dlc_counts.y + sa_total)
			sync_ratio = 0.20 + 0.72 * clampf(float(total_done) / float(total_steps), 0.0, 1.0)
		var timed_out: bool = _t >= _boot_max_time
		if not all_done and not timed_out:
			target = minf(maxf(target * 0.5, sync_ratio), 0.92)
		elif _t >= _min_time:
			target = 1.0
		if _progress >= 0.95:
			_custom_status = Loc.t("load.stage3", STAGES[3])
		elif not rc_done and rc_status != "":
			_custom_status = rc_status
		elif not dlc_done and dlc_status != "":
			_custom_status = dlc_status
		elif not sa_done and sa_status != "":
			_custom_status = sa_status
		else:
			_custom_status = "Cache lokal siap"
	elif _hold:
		target = minf(target, 0.9)
	_progress = move_toward(_progress, target, delta * 0.9)
	_update_bar()
	# logo berdenyut pelan
	if _t > 0.7:
		var pulse := 1.0 + sin(_t * 2.0) * 0.012
		_logo_box.scale = Vector2(pulse, pulse)
	if not _closing and _covered_sent and not _hold and _progress >= 0.999:
		_close()


func _update_bar() -> void:
	var w: float = maxf(16.0, _bar.size.x * _progress)
	_fill.position = Vector2.ZERO
	_fill.size = Vector2(minf(w, _bar.size.x), _bar.size.y)
	_pct.text = "%d%%" % int(round(_progress * 100.0))
	var idx := clampi(int(_progress * STAGES.size()), 0, STAGES.size() - 1)
	if _prefix != "":
		_status.text = _prefix
	elif _boot_sync and _custom_status != "":
		_status.text = _custom_status
	else:
		_status.text = Loc.t("load.stage%d" % idx, STAGES[idx])


func _close() -> void:
	_closing = true
	finished.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		visible = false
		busy = false
		set_process(false)
	)
