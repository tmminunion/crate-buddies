extends Control
# SponsorAdModal.gd — Kartu Sponsor Berhadiah Koin (Self-Hosted Rewarded Ad, 5 detik, jelas berlabel SPONSOR).

signal reward_claimed(coins: int)

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const PlayerWallet = preload("res://scripts/PlayerWallet.gd")

var _ad: Dictionary = {}
var _countdown: float = 5.0
var _claimed: bool = false
var _banner_tex: TextureRect = null
var _claim_btn: Button = null
var _title_lbl: Label = null
var _sub_lbl: Label = null

func _ready() -> void:
	top_level = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	SponsorAds.texture_ready.connect(_on_tex_ready)
	open_ad()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.09, 0.84)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var card := LobbyKit.hud_panel("🎁 SPONSOR · BONUS KOIN", LobbyKit.GOLD, [LobbyKit.pill("IKLAN", Color(0.16, 0.56, 0.92), Color(1, 1, 1))])
	card.custom_minimum_size = Vector2(580, 400)
	cc.add_child(card)
	var vb: VBoxContainer = card.body

	# Area banner sponsor (gambar dari URL atau kartu cyberpunk default)
	var banner_panel := PanelContainer.new()
	banner_panel.custom_minimum_size = Vector2(0, 172)
	banner_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner_panel.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.04, 0.12, 0.28, 0.95), 14, LobbyKit.NEON, 2, 0.30, 4))
	vb.add_child(banner_panel)

	_banner_tex = TextureRect.new()
	_banner_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_banner_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	banner_panel.add_child(_banner_tex)

	_title_lbl = UiTheme.label("THE CUP TIP · SPONSOR", 20, UiTheme.COL_GOLD, 5)
	vb.add_child(_title_lbl)

	_sub_lbl = UiTheme.label("", 14, UiTheme.COL_TEXT, 3)
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_sub_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var visit_b := LobbyKit.btn("🌐 KUNJUNGI", Color(0.12, 0.54, 0.90), 15, Vector2(150, 50))
	visit_b.pressed.connect(func():
		var url: String = String(_ad.get("click_url", ""))
		if url.begins_with("http"):
			SponsorAds.track_event(String(_ad.get("id", "")), "click")
			OS.shell_open(url)
	)
	row.add_child(visit_b)

	_claim_btn = LobbyKit.btn("⏳ TUNGGU 5s...", Color(0.14, 0.74, 0.42), 16, Vector2(0, 50))
	_claim_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_claim_btn.disabled = true
	_claim_btn.pressed.connect(_on_claim_pressed)
	row.add_child(_claim_btn)

	var close_b := LobbyKit.btn("✕", Color(0.32, 0.36, 0.48), 16, Vector2(52, 50))
	close_b.pressed.connect(func(): visible = false)
	row.add_child(close_b)

func open_ad() -> void:
	_ad = SponsorAds.pick_ad("lobby")
	_countdown = 5.0
	_claimed = false
	visible = true
	_title_lbl.text = String(_ad.get("title", "SPONSOR THE CUP TIP"))
	_sub_lbl.text = String(_ad.get("subtitle", "Terima kasih telah mendukung The Cup Tip!"))
	var aid: String = String(_ad.get("id", ""))
	var tex: Texture2D = SponsorAds.get_texture(aid)
	if tex != null:
		_banner_tex.texture = tex
	elif ResourceLoader.exists("res://assets/menu_bg.jpg"):
		_banner_tex.texture = load("res://assets/menu_bg.jpg") as Texture2D
	_claim_btn.disabled = true
	_claim_btn.text = "⏳ TUNGGU 5s..."
	SponsorAds.track_event(aid, "impression")
	set_process(true)

func _on_tex_ready(ad_id: String, tex: Texture2D) -> void:
	if ad_id == String(_ad.get("id", "")) and _banner_tex != null:
		_banner_tex.texture = tex

func _process(delta: float) -> void:
	if not visible or _claimed:
		set_process(false)
		return
	if _countdown > 0.0:
		_countdown = maxf(0.0, _countdown - delta)
		var sec: int = ceili(_countdown)
		if sec > 0:
			_claim_btn.text = "⏳ TUNGGU %ds..." % sec
		else:
			var rw: int = int(_ad.get("reward_coins", 250))
			_claim_btn.text = "🎁 KLAIM +%d KOIN" % rw
			_claim_btn.disabled = false
			set_process(false)

func _on_claim_pressed() -> void:
	if _claimed:
		return
	_claimed = true
	var rw: int = int(_ad.get("reward_coins", 250))
	PlayerWallet.add_coins(rw)
	SponsorAds.track_event(String(_ad.get("id", "")), "reward")
	reward_claimed.emit(rw)
	visible = false
