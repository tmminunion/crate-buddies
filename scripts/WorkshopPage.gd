extends VBoxContainer
# WorkshopPage.gd — Halaman mandiri Bengkel Kustomisasi Buddy & Victory Shop (V4).
# Menggunakan pratinjau vektor 2D berlapis (Control._draw) agar 100% stabil & ringan di GL Compatibility Android.

const UiTheme = preload("res://scripts/UiTheme.gd")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")
const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.22)
const COPPER: Color = Color(0.92, 0.54, 0.20)

signal back_requested

var _active_slot: String = "finish"
var _vp_lbl: Label = null
var _status_lbl: Label = null
var _preview: Control = null
var _loadout_box: VBoxContainer = null
var _items_box: VBoxContainer = null
var _tab_btns: Dictionary = {}
var _busy_item: String = ""

class BuddyPreviewCanvas extends Control:
	var loadout: Dictionary = BuddyCosmetics.DEFAULT_LOADOUT.duplicate(true)
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(280, 265)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func set_loadout(ld: Dictionary) -> void:
		loadout = BuddyCosmetics.sanitize_loadout(ld)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 40.0 or sz.y < 40.0:
			return
		var cx: float = sz.x * 0.5
		var bob: float = sin(_t * 3.1) * 4.5
		var base_y: float = sz.y * 0.78

		var finish_id: String = String(loadout.get("finish", "finish_copper"))
		var hat_id: String = String(loadout.get("hat", "hat_none"))
		var trail_id: String = String(loadout.get("trail", "trail_none"))
		var celeb_id: String = String(loadout.get("celeb", "celeb_classic"))

		var fin_item: Dictionary = BuddyCosmetics.get_item(finish_id)
		var body_col: Color = fin_item.get("color", Color(0.83, 0.45, 0.21))
		var body_hi: Color = fin_item.get("accent", Color(1.0, 0.74, 0.45))
		var celeb_d: Dictionary = BuddyCosmetics.celeb_theme(celeb_id)
		var accent_col: Color = celeb_d.get("accent", Color(1.0, 0.84, 0.18))
		var rim_col: Color = celeb_d.get("rim", Color(0.20, 0.90, 1.0))

		# 1. Aura panggung belakang sesuai tema selebrasi
		draw_circle(Vector2(cx, sz.y * 0.48), minf(sz.x, sz.y) * 0.40, Color(accent_col.r, accent_col.g, accent_col.b, 0.11))
		draw_circle(Vector2(cx, sz.y * 0.48), minf(sz.x, sz.y) * 0.28, Color(rim_col.r, rim_col.g, rim_col.b, 0.12))
		for s_i in range(6):
			var sa: float = _t * 0.9 + TAU * float(s_i) / 6.0
			var sr: float = 86.0 + sin(_t * 2.2 + float(s_i)) * 8.0
			var sp := Vector2(cx + cos(sa) * sr, sz.y * 0.46 + sin(sa) * (sr * 0.62))
			draw_circle(sp, 3.0 if s_i % 2 == 0 else 2.2, Color(accent_col.r, accent_col.g, accent_col.b, 0.55))

		# 2. Podium + efek trail animasi di pijakan kaki
		draw_set_transform(Vector2(cx, base_y + 16.0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 88.0, Color(0.05, 0.11, 0.24, 0.90))
		draw_arc(Vector2.ZERO, 84.0, 0.0, TAU, 36, Color(rim_col.r, rim_col.g, rim_col.b, 0.85), 4.0)
		if trail_id == "trail_holo":
			var pulse_r: float = 52.0 + fmod(_t * 48.0, 44.0)
			var p_alpha: float = clampf(1.0 - (pulse_r - 52.0) / 44.0, 0.0, 1.0)
			draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 32, Color(0.14, 0.94, 1.0, p_alpha * 0.9), 4.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if trail_id == "trail_sparks" or trail_id == "trail_solar":
			var sp_col: Color = Color(1.0, 0.86, 0.22) if trail_id == "trail_solar" else Color(1.0, 0.54, 0.14)
			for k in range(7):
				var prog: float = fmod(_t * 1.4 + float(k) * 0.19, 1.0)
				var px: float = cx - 58.0 + float(k) * 19.0 + sin(_t * 4.0 + float(k)) * 5.0
				var py: float = base_y + 12.0 - prog * 44.0
				var sz_p: float = (1.0 - prog) * 6.0 + 1.5
				draw_rect(Rect2(px - sz_p * 0.5, py - sz_p * 0.5, sz_p, sz_p), Color(sp_col.r, sp_col.g, sp_col.b, 1.0 - prog))

		# 3. Kaki pendek + sepatu biru
		var by: float = base_y + bob
		for sx in [-22.0, 22.0]:
			draw_rect(Rect2(cx + sx - 10.0, by - 14.0, 20.0, 18.0), body_col.darkened(0.14))
			draw_circle(Vector2(cx + sx, by + 6.0), 14.0, Color(0.09, 0.22, 0.54))
			draw_rect(Rect2(cx + sx - 14.0, by + 10.0, 28.0, 7.0), Color(0.08, 0.10, 0.15))

		# 4. Lengan kiri & kanan mengikuti finish
		for sx in [-56.0, 56.0]:
			draw_rect(Rect2(cx + sx - 12.0, by - 78.0, 24.0, 20.0), Color(0.09, 0.22, 0.54))
			draw_rect(Rect2(cx + sx - 9.0, by - 60.0, 18.0, 34.0), body_col)
			draw_circle(Vector2(cx + sx, by - 22.0), 12.0, Color(0.09, 0.22, 0.54))

		# 5. Badan & kubah Cup Tip (silinder + kubah atas) sesuai finish aktif
		var body_w: float = 96.0
		var body_h: float = 114.0
		var body_top: float = by - 126.0
		draw_circle(Vector2(cx, body_top), body_w * 0.5, body_col)
		draw_rect(Rect2(cx - body_w * 0.5, body_top, body_w, body_h), body_col)
		# Kilau metalik vertikal kiri
		draw_rect(Rect2(cx - body_w * 0.34, body_top - 10.0, 16.0, body_h + 6.0), Color(body_hi.r, body_hi.g, body_hi.b, 0.42))
		draw_circle(Vector2(cx - 18.0, body_top - 18.0), 13.0, Color(body_hi.r, body_hi.g, body_hi.b, 0.38))
		if finish_id == "finish_plasma":
			draw_arc(Vector2(cx, body_top), body_w * 0.52, PI, TAU, 24, Color(0.58, 0.28, 1.0, 0.85), 3.5)

		# 6. Cincin baju tim biru + garis neon cyan
		draw_rect(Rect2(cx - body_w * 0.5 - 3.0, by - 66.0, body_w + 6.0, 52.0), Color(0.09, 0.22, 0.54))
		draw_rect(Rect2(cx - body_w * 0.5 - 3.0, by - 44.0, body_w + 6.0, 6.0), Color(0.16, 0.92, 1.0))
		draw_rect(Rect2(cx - 15.0, by - 60.0, 30.0, 12.0), Color(0.86, 0.90, 0.96))

		# 7. Ikat kepala + headphone
		draw_rect(Rect2(cx - body_w * 0.5 - 2.0, body_top - 10.0, body_w + 4.0, 16.0), Color(0.09, 0.22, 0.54))
		for sx in [-52.0, 52.0]:
			draw_rect(Rect2(cx + sx - 8.0, body_top - 18.0, 16.0, 32.0), Color(0.10, 0.12, 0.18))
			draw_rect(Rect2(cx + sx - 4.0, body_top - 12.0, 8.0, 20.0), Color(0.16, 0.92, 1.0))

		# 8. Mata ekspresif + alis + senyum
		for sx in [-18.0, 18.0]:
			draw_circle(Vector2(cx + sx, body_top + 24.0), 12.0, Color(0.98, 0.99, 1.0))
			draw_circle(Vector2(cx + sx, body_top + 25.0), 6.5, Color(0.08, 0.10, 0.15))
			draw_circle(Vector2(cx + sx - 2.5, body_top + 22.0), 2.3, Color(1, 1, 1))
		draw_line(Vector2(cx - 28.0, body_top + 8.0), Vector2(cx - 8.0, body_top + 12.0), Color(0.08, 0.10, 0.15), 4.0)
		draw_line(Vector2(cx + 28.0, body_top + 8.0), Vector2(cx + 8.0, body_top + 12.0), Color(0.08, 0.10, 0.15), 4.0)
		draw_arc(Vector2(cx, body_top + 38.0), 10.0, 0.25, PI - 0.25, 14, Color(0.08, 0.10, 0.15), 3.2)

		# 9. Aksesori Kepala (hat)
		if hat_id == "hat_visor":
			draw_rect(Rect2(cx - 46.0, body_top - 22.0, 92.0, 28.0), Color(0.10, 0.14, 0.22))
			draw_rect(Rect2(cx - 38.0, body_top - 16.0, 76.0, 14.0), Color(0.14, 0.94, 1.0))
		elif hat_id == "hat_hardhat":
			draw_circle(Vector2(cx, body_top - 26.0), 46.0, Color(1.0, 0.78, 0.08))
			draw_rect(Rect2(cx - 56.0, body_top - 28.0, 112.0, 11.0), Color(0.95, 0.70, 0.05))
			draw_rect(Rect2(cx - 12.0, body_top - 42.0, 24.0, 14.0), Color(0.12, 0.15, 0.20))
			draw_circle(Vector2(cx, body_top - 35.0), 5.5, Color(0.95, 1.0, 0.90))
		elif hat_id == "hat_crown":
			var cy_base: float = body_top - 42.0
			var pts := PackedVector2Array([
				Vector2(cx - 34.0, cy_base),
				Vector2(cx - 38.0, cy_base - 26.0),
				Vector2(cx - 16.0, cy_base - 12.0),
				Vector2(cx, cy_base - 34.0),
				Vector2(cx + 16.0, cy_base - 12.0),
				Vector2(cx + 38.0, cy_base - 26.0),
				Vector2(cx + 34.0, cy_base),
			])
			draw_colored_polygon(pts, Color(1.0, 0.82, 0.16))
			draw_polyline(pts, Color(1.0, 0.95, 0.62), 2.0, true)
			draw_circle(Vector2(cx, cy_base - 9.0), 5.5, Color(0.16, 0.95, 1.0))

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()
	_connect_signals()
	refresh()

func _panel_sb(bg: Color, border: Color, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(16)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(pad)
	return sb

func _build_ui() -> void:
	# Header atas
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	add_child(head)

	var back_b := UiTheme.btn("◀ Kembali", Color(0.22, 0.30, 0.46), 16, Vector2(134, 44))
	back_b.pressed.connect(func(): back_requested.emit())
	head.add_child(back_b)

	var title_l := UiTheme.label("🛠️ BENGKEL BUDDY & VICTORY SHOP", 24, GOLD, 6)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(title_l)

	var vp_box := PanelContainer.new()
	vp_box.add_theme_stylebox_override("panel", _panel_sb(Color(0.18, 0.11, 0.03, 0.96), Color(GOLD.r, GOLD.g, GOLD.b, 0.90), 8))
	head.add_child(vp_box)
	_vp_lbl = UiTheme.label("🏆 0 VP", 17, GOLD, 4)
	vp_box.add_child(_vp_lbl)

	var sync_b := UiTheme.btn("↻ Sinkron", Color(0.10, 0.42, 0.62), 14, Vector2(110, 44))
	sync_b.pressed.connect(_on_sync_pressed)
	head.add_child(sync_b)

	# Body 2 kolom: kiri pratinjau Buddy + loadout aktif, kanan tab & katalog shop
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	# Kolom Kiri — Pratinjau Buddy
	var left_card := PanelContainer.new()
	left_card.custom_minimum_size = Vector2(335, 0)
	left_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.08, 0.19, 0.95), Color(NEON.r, NEON.g, NEON.b, 0.72), 12))
	body.add_child(left_card)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	left_card.add_child(left_vb)

	var prev_hdr := UiTheme.label("PRATINJAU BUDDY AKTIF", 15, NEON, 4)
	left_vb.add_child(prev_hdr)

	_preview = BuddyPreviewCanvas.new()
	left_vb.add_child(_preview)

	var sep := HSeparator.new()
	left_vb.add_child(sep)

	_loadout_box = VBoxContainer.new()
	_loadout_box.add_theme_constant_override("separation", 4)
	left_vb.add_child(_loadout_box)

	var tip_l := UiTheme.label("💡 Semua item murni kosmetik · Beli pakai VP hasil menang!", 11, Color(0.70, 0.84, 0.98), 2)
	tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_vb.add_child(tip_l)

	# Kolom Kanan — Tab Kategori + Katalog
	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.03, 0.07, 0.16, 0.95), Color(COPPER.r, COPPER.g, COPPER.b, 0.72), 12))
	body.add_child(right_card)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 10)
	right_card.add_child(right_vb)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	right_vb.add_child(tabs)

	for slot in BuddyCosmetics.SLOT_ORDER:
		var lbl: String = String(BuddyCosmetics.SLOT_META[slot]["label"])
		var tb := UiTheme.btn(lbl, Color(0.12, 0.22, 0.42), 13, Vector2(0, 40))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_slot: String = String(slot)
		tb.pressed.connect(func(): _select_slot(cap_slot))
		tabs.add_child(tb)
		_tab_btns[cap_slot] = tb

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(sc)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 8)
	sc.add_child(_items_box)

	_status_lbl = UiTheme.label("Pilih kosmetik favoritmu untuk dipasang atau dibeli dengan VP.", 12, Color(0.78, 0.90, 1.0), 2)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right_vb.add_child(_status_lbl)

func _connect_signals() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_signal("shop_loaded") and not rc.shop_loaded.is_connected(_on_shop_loaded):
		rc.shop_loaded.connect(_on_shop_loaded)
	if rc.has_signal("item_purchased") and not rc.item_purchased.is_connected(_on_item_purchased):
		rc.item_purchased.connect(_on_item_purchased)
	if rc.has_signal("cosmetics_changed") and not rc.cosmetics_changed.is_connected(_on_cosmetics_changed):
		rc.cosmetics_changed.connect(_on_cosmetics_changed)

func refresh() -> void:
	_redraw_all()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("fetch_shop"):
		rc.fetch_shop()

func refresh_all() -> void:
	refresh()

func _on_sync_pressed() -> void:
	_set_status("Menyinkronkan saldo VP & inventaris dari server...", NEON)
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("fetch_shop"):
		rc.fetch_shop()

func _select_slot(slot: String) -> void:
	_active_slot = slot
	_redraw_all()

func _set_status(msg: String, col: Color = Color(0.78, 0.90, 1.0)) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)

func _on_shop_loaded(ok: bool, _data: Dictionary) -> void:
	_busy_item = ""
	if ok:
		_set_status("Victory Shop tersinkron dengan Turso! ✨", Color(0.32, 0.96, 0.68))
	else:
		_set_status("Mode offline · menampilkan katalog & loadout lokal tersimpan.", Color(0.98, 0.80, 0.36))
	_redraw_all()

func _on_item_purchased(ok: bool, _item_id: String, message: String) -> void:
	_busy_item = ""
	if ok:
		_set_status("✅ " + message, Color(0.30, 0.98, 0.62))
	else:
		_set_status("⚠️ " + message, Color(1.0, 0.48, 0.42))
	_redraw_all()

func _on_cosmetics_changed(_loadout: Dictionary) -> void:
	_redraw_all()

func _redraw_all() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	var vp_val: int = int(rc.vp_total) if (rc != null and "vp_total" in rc) else 0
	var ld: Dictionary = rc.get_equipped_cosmetics() if (rc != null and rc.has_method("get_equipped_cosmetics")) else BuddyCosmetics.DEFAULT_LOADOUT.duplicate(true)
	var srv_cat: Array = rc.shop_catalog if (rc != null and "shop_catalog" in rc) else []

	if _vp_lbl != null:
		_vp_lbl.text = "🏆 %d VP" % vp_val
	if _preview != null and _preview.has_method("set_loadout"):
		_preview.set_loadout(ld)

	# Update gaya tombol tab
	for s_key in _tab_btns.keys():
		var tb: Button = _tab_btns[s_key] as Button
		if tb == null:
			continue
		var active: bool = (String(s_key) == _active_slot)
		var bg_c: Color = Color(0.78, 0.44, 0.12) if active else Color(0.10, 0.20, 0.38)
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg_c
		sb.set_corner_radius_all(12)
		sb.border_color = GOLD if active else Color(0.24, 0.42, 0.72, 0.65)
		sb.set_border_width_all(2)
		tb.add_theme_stylebox_override("normal", sb)
		tb.add_theme_stylebox_override("hover", sb)
		tb.add_theme_stylebox_override("pressed", sb)

	# Update ringkasan loadout aktif di kiri
	if _loadout_box != null:
		for ch in _loadout_box.get_children():
			ch.queue_free()
		for slot in BuddyCosmetics.SLOT_ORDER:
			var cur_id: String = String(ld.get(slot, BuddyCosmetics.DEFAULT_LOADOUT[slot]))
			var info: Dictionary = BuddyCosmetics.get_item(cur_id)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_loadout_box.add_child(row)
			var k_l := UiTheme.label(String(BuddyCosmetics.SLOT_META[slot]["short"]) + ":", 12, Color(0.68, 0.80, 0.96), 2)
			k_l.custom_minimum_size = Vector2(78, 0)
			k_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.add_child(k_l)
			var v_txt: String = "%s %s" % [String(info.get("icon", "•")), String(info.get("title", cur_id))]
			var v_l := UiTheme.label(v_txt, 12, GOLD, 2)
			v_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.add_child(v_l)

	# Update daftar kartu item di tab aktif
	if _items_box == null:
		return
	for ch in _items_box.get_children():
		ch.queue_free()

	var items: Array = BuddyCosmetics.items_for_slot(_active_slot, srv_cat)
	var equipped_id: String = String(ld.get(_active_slot, ""))
	for item in items:
		var iid: String = String(item["item_id"])
		var cost: int = maxi(0, int(item.get("cost_vp", 0)))
		var owned: bool = (cost <= 0) or (rc != null and rc.has_method("is_cosmetic_owned") and rc.is_cosmetic_owned(iid))
		var equipped: bool = (iid == equipped_id)

		var border_col: Color = Color(0.24, 0.96, 0.58) if equipped else (NEON if owned else Color(0.32, 0.44, 0.66, 0.65))
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.11, 0.24, 0.96), border_col, 10))
		_items_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		# Swatch warna + ikon
		var swatch := PanelContainer.new()
		swatch.custom_minimum_size = Vector2(54, 54)
		var sw_col: Color = item.get("color", COPPER)
		var sw_acc: Color = item.get("accent", GOLD)
		swatch.add_theme_stylebox_override("panel", _panel_sb(sw_col, sw_acc, 4))
		hb.add_child(swatch)
		var ic_l := UiTheme.label(String(item.get("icon", "✨")), 22, Color(1, 1, 1), 3)
		swatch.add_child(ic_l)

		# Info item
		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 2)
		hb.add_child(info_vb)

		var name_l := UiTheme.label(String(item.get("title", iid)), 16, Color(1, 1, 1), 3)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info_vb.add_child(name_l)

		var sub_l := UiTheme.label(String(item.get("subtitle", "")), 12, Color(0.76, 0.86, 0.98), 2)
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_vb.add_child(sub_l)

		var price_txt: String = "GRATIS · Default" if cost <= 0 else ("DIMILIKI" if owned else "Harga: 🏆 %d VP" % cost)
		var price_col: Color = Color(0.42, 0.96, 0.68) if owned else GOLD
		var price_l := UiTheme.label(price_txt, 12, price_col, 2)
		price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info_vb.add_child(price_l)

		# Tombol Aksi
		var btn_txt: String = ""
		var btn_col: Color = Color(0.20, 0.28, 0.42)
		var btn_disabled: bool = false
		if equipped:
			btn_txt = "✓ DIPAKAI"
			btn_col = Color(0.12, 0.62, 0.36)
			btn_disabled = true
		elif owned:
			btn_txt = "PASANG"
			btn_col = Color(0.12, 0.48, 0.82)
		elif _busy_item == iid:
			btn_txt = "MEMBELI..."
			btn_col = Color(0.42, 0.36, 0.16)
			btn_disabled = true
		elif vp_val >= cost:
			btn_txt = "BELI · %d VP" % cost
			btn_col = Color(0.84, 0.52, 0.10)
		else:
			btn_txt = "🔒 %d VP" % cost
			btn_col = Color(0.22, 0.26, 0.34)
			btn_disabled = true

		var act_b := UiTheme.btn(btn_txt, btn_col, 14, Vector2(138, 46))
		act_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act_b.disabled = btn_disabled
		var cap_id: String = iid
		var cap_slot: String = _active_slot
		var cap_owned: bool = owned
		var cap_title: String = String(item.get("title", iid))
		act_b.pressed.connect(func():
			var rcn: Node = get_node_or_null("/root/RankingClient")
			if rcn == null:
				return
			if cap_owned:
				if rcn.has_method("equip_cosmetic") and rcn.equip_cosmetic(cap_slot, cap_id):
					_set_status("✨ %s berhasil dipasang ke Buddy!" % cap_title, Color(0.32, 0.96, 0.68))
			else:
				_busy_item = cap_id
				_set_status("Memproses pembelian %s..." % cap_title, GOLD)
				_redraw_all()
				if rcn.has_method("buy_cosmetic"):
					rcn.buy_cosmetic(cap_id)
		)
		hb.add_child(act_b)
