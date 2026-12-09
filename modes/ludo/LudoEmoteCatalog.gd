extends RefCounted
# LudoEmoteCatalog.gd — Katalog Emote & Objek Lempar 3D (Roket, Tomat, Petir, Bunga) untuk 3D Ludo.
# Default seluruh emote bawaan GRATIS (free).
# Status kunci/harga VP dan tambahan emote baru dikendalikan secara live dari Admin Panel (server DLC: id `emote_<slug>`).

static var _emoji_font: Font = null

static func get_emoji_font() -> Font:
	if _emoji_font != null:
		return _emoji_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Noto Color Emoji",
		"SamsungColorEmoji",
		"Apple Color Emoji",
		"Segoe UI Emoji",
		"EmojiOne Color",
		"Twemoji",
		"sans-serif",
	])
	sf.allow_system_fallback = true
	sf.multichannel_signed_distance_field = false
	_emoji_font = sf
	return _emoji_font

static var _tex_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}

static func clear_cache() -> void:
	_tex_cache.clear()
	_icon_cache.clear()

static func get_emote_anim_info(emote_id: String) -> Dictionary:
	var eid: String = emote_id.strip_edges().to_lower()
	if eid == "":
		return {"is_animated": false, "frames": 1, "cols": 1, "rows": 1, "fps": 0.0}
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_item_meta"):
		var meta: Dictionary = dlc.call("get_item_meta", "emote_" + eid) as Dictionary
		if not meta.is_empty():
			var frames: int = maxi(1, int(meta.get("frames", 1)))
			var cols: int = maxi(1, int(meta.get("cols", frames)))
			var rows: int = maxi(1, int(meta.get("rows", 1)))
			var fps: float = clampf(float(meta.get("fps", 10.0)), 1.0, 30.0)
			var is_anim: bool = (frames > 1) and (cols * rows >= frames)
			return {
				"is_animated": is_anim,
				"frames": frames,
				"cols": cols,
				"rows": rows,
				"fps": fps if is_anim else 0.0,
			}
	return {"is_animated": false, "frames": 1, "cols": 1, "rows": 1, "fps": 0.0}

static func get_emote_texture(emote_id: String) -> Texture2D:
	var eid: String = emote_id.strip_edges().to_lower()
	if eid == "":
		return null
	if _tex_cache.has(eid):
		return _tex_cache[eid] as Texture2D
	var res_path: String = "res://assets/emotes/%s.png" % eid
	if ResourceLoader.exists(res_path):
		var t: Texture2D = load(res_path) as Texture2D
		if t != null:
			_tex_cache[eid] = t
			return t
	for dlc_p in [
		"user://dlc/cosmetics/emote_%s.png" % eid,
		"user://dlc/cosmetics/emote_%s.webp" % eid,
		"user://dlc/cosmetics/emote_%s.jpg" % eid,
		"user://dlc/cosmetics/%s.png" % eid,
		"user://dlc/cosmetics/%s.webp" % eid,
		"user://dlc/maps/emote_%s.img" % eid,
	]:
		if FileAccess.file_exists(dlc_p):
			var img := Image.new()
			if img.load(dlc_p) == OK:
				var it: Texture2D = ImageTexture.create_from_image(img)
				_tex_cache[eid] = it
				return it
	return null

static func get_emote_icon_texture(emote_id: String) -> Texture2D:
	var eid: String = emote_id.strip_edges().to_lower()
	if eid == "":
		return null
	if _icon_cache.has(eid):
		return _icon_cache[eid] as Texture2D
	var base_tex: Texture2D = get_emote_texture(eid)
	if base_tex == null:
		return null
	var anim: Dictionary = get_emote_anim_info(eid)
	if bool(anim.get("is_animated", false)):
		var cols: int = maxi(1, int(anim.get("cols", 1)))
		var rows: int = maxi(1, int(anim.get("rows", 1)))
		var fw: float = float(base_tex.get_width()) / float(cols)
		var fh: float = float(base_tex.get_height()) / float(rows)
		if fw >= 8.0 and fh >= 8.0:
			var at := AtlasTexture.new()
			at.atlas = base_tex
			at.region = Rect2(0.0, 0.0, fw, fh)
			_icon_cache[eid] = at
			return at
	_icon_cache[eid] = base_tex
	return base_tex

const BUILTIN_EMOTES: Array = [
	{
		"id": "like",
		"icon": "👍",
		"title": "Like",
		"msg": "Mantap bos!",
		"category": "emote",
		"pawn_anim": "cheer",
		"color": "#28dcff",
	},
	{
		"id": "laugh",
		"icon": "😂",
		"title": "Ngakak",
		"msg": "Wkwk ngakak!",
		"category": "emote",
		"pawn_anim": "dance",
		"color": "#ffd84d",
	},
	{
		"id": "angry",
		"icon": "😡",
		"title": "Marah",
		"msg": "Awas ya, balas dendam!",
		"category": "emote",
		"pawn_anim": "taunt",
		"color": "#ff4252",
	},
	{
		"id": "annoyed",
		"icon": "😤",
		"title": "Sebel",
		"msg": "Duh sebel banget!",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#ff8a3d",
	},
	{
		"id": "fire",
		"icon": "🔥",
		"title": "On Fire",
		"msg": "Lagi hoki parah!",
		"category": "emote",
		"pawn_anim": "spin",
		"color": "#ff9e22",
	},
	{
		"id": "plead",
		"icon": "🙏",
		"title": "Ampun",
		"msg": "Jangan makan pionku!",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#9a7aff",
	},
	{
		"id": "grin",
		"icon": "😁",
		"title": "Senyum",
		"msg": "Santai dulu!",
		"category": "emote",
		"pawn_anim": "cheer",
		"color": "#ffd84d",
	},
	{
		"id": "rofl",
		"icon": "🤣",
		"title": "Ngakak Parah",
		"msg": "Wkwkwk!",
		"category": "emote",
		"pawn_anim": "dance",
		"color": "#ffd84d",
	},
	{
		"id": "love",
		"icon": "😍",
		"title": "Keren",
		"msg": "Keren banget!",
		"category": "emote",
		"pawn_anim": "cheer",
		"color": "#ff62b0",
	},
	{
		"id": "party",
		"icon": "🥳",
		"title": "Pesta",
		"msg": "Yeay menang!",
		"category": "emote",
		"pawn_anim": "dance",
		"color": "#38e8ff",
	},
	{
		"id": "cry",
		"icon": "😭",
		"title": "Nangis",
		"msg": "Yah dimakan!",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#58a8ff",
	},
	{
		"id": "tongue",
		"icon": "😜",
		"title": "Wlee",
		"msg": "Wlee gak kena!",
		"category": "emote",
		"pawn_anim": "taunt",
		"color": "#ff9e22",
	},
	{
		"id": "swear",
		"icon": "🤬",
		"title": "Kesel",
		"msg": "Awas kau ya!",
		"category": "emote",
		"pawn_anim": "taunt",
		"color": "#ff3244",
	},
	{
		"id": "shock",
		"icon": "😲",
		"title": "Kaget",
		"msg": "Wah gila!",
		"category": "emote",
		"pawn_anim": "spin",
		"color": "#a87aff",
	},
	{
		"id": "eyeroll",
		"icon": "🙄",
		"title": "Hadeh",
		"msg": "Hadeh lama banget...",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#88a4cc",
	},
	{
		"id": "sparkle",
		"icon": "✨",
		"title": "Hoki",
		"msg": "Hoki banget!",
		"category": "emote",
		"pawn_anim": "cheer",
		"color": "#ffe252",
	},
	{
		"id": "boom",
		"icon": "💥",
		"title": "Boom",
		"msg": "BOOOOM!",
		"category": "emote",
		"pawn_anim": "spin",
		"color": "#ff6a22",
	},
	{
		"id": "cool",
		"icon": "😎",
		"title": "Keren Abis",
		"msg": "Santai, gue jago!",
		"category": "emote",
		"pawn_anim": "cheer",
		"color": "#38e8ff",
	},
	{
		"id": "think",
		"icon": "🤔",
		"title": "Mikir",
		"msg": "Hmm, jalan yang mana ya?",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#ffd84d",
	},
	{
		"id": "sleep",
		"icon": "😴",
		"title": "Ngantuk",
		"msg": "Lama amat, ngantuk nih...",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#88a4cc",
	},
	{
		"id": "smirk",
		"icon": "😏",
		"title": "Sinis",
		"msg": "Hehe, tunggu aja...",
		"category": "emote",
		"pawn_anim": "taunt",
		"color": "#ff8a3d",
	},
	{
		"id": "sweat",
		"icon": "😅",
		"title": "Nyaris",
		"msg": "Fiuh, hampir aja!",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#58a8ff",
	},
	{
		"id": "wink",
		"icon": "😉",
		"title": "Kedip",
		"msg": "Tenang, aman kok!",
		"category": "emote",
		"pawn_anim": "cheer",
		"color": "#ffd84d",
	},
	{
		"id": "skull",
		"icon": "💀",
		"title": "Tamat",
		"msg": "Tamat sudah...",
		"category": "emote",
		"pawn_anim": "dizzy",
		"color": "#88a4cc",
	},
	{
		"id": "clown",
		"icon": "🤡",
		"title": "Badut",
		"msg": "Kena prank!",
		"category": "emote",
		"pawn_anim": "taunt",
		"color": "#ff6ec7",
	},
	{
		"id": "clap",
		"icon": "👏",
		"title": "Tepuk Tangan",
		"msg": "Hebat, hebat!",
		"category": "emote",
		"pawn_anim": "cheer",
		"color": "#ffd84d",
	},
	{
		"id": "dislike",
		"icon": "👎",
		"title": "Payah",
		"msg": "Yah, payah!",
		"category": "emote",
		"pawn_anim": "taunt",
		"color": "#ff4252",
	},
	{
		"id": "trophy",
		"icon": "🏆",
		"title": "Juara",
		"msg": "Juaranya datang!",
		"category": "emote",
		"pawn_anim": "dance",
		"color": "#ffd84d",
	},
	{
		"id": "crown",
		"icon": "👑",
		"title": "Raja",
		"msg": "Raja Ludo nih!",
		"category": "emote",
		"pawn_anim": "spin",
		"color": "#ffe252",
	},
	{
		"id": "rocket",
		"icon": "🚀",
		"title": "Roket",
		"msg": "Meluncurkan roket ke %s!",
		"category": "throw",
		"pawn_anim": "taunt",
		"color": "#ff5522",
	},
	{
		"id": "tomato",
		"icon": "🍅",
		"title": "Tomat",
		"msg": "Melempar tomat ke %s!",
		"category": "throw",
		"pawn_anim": "taunt",
		"color": "#e82c38",
	},
	{
		"id": "bolt",
		"icon": "⚡",
		"title": "Petir",
		"msg": "Menyambar %s dengan petir!",
		"category": "throw",
		"pawn_anim": "spin",
		"color": "#38e8ff",
	},
	{
		"id": "flower",
		"icon": "💐",
		"title": "Bunga",
		"msg": "Mengirim bunga respek ke %s!",
		"category": "throw",
		"pawn_anim": "cheer",
		"color": "#ff6ec7",
	},
	{
		"id": "mud",
		"icon": "💩",
		"title": "Lumpur",
		"msg": "Melempar lumpur sawah ke %s!",
		"category": "throw",
		"pawn_anim": "taunt",
		"color": "#9a5b28",
	},
	{
		"id": "duck",
		"icon": "🦆",
		"title": "Bebek",
		"msg": "Melepas bebek sawah ke %s!",
		"category": "throw",
		"pawn_anim": "dance",
		"color": "#f59e0b",
	},
	{
		"id": "tumpeng",
		"icon": "🍛",
		"title": "Tumpeng",
		"msg": "Mengirim nasi tumpeng selamatan ke %s!",
		"category": "throw",
		"pawn_anim": "cheer",
		"color": "#facc15",
	},
	# --- Global Pawn Action & Dance Emotes (berlaku untuk semua pion .glb & bawaan) ---
	{
		"id": "act_disco",
		"icon": "💃",
		"title": "Disko",
		"msg": "Joget disko bareng!",
		"category": "action",
		"pawn_anim": "disco",
		"color": "#ff4fd8",
	},
	{
		"id": "act_backflip",
		"icon": "🤸",
		"title": "Salto",
		"msg": "Salto belakang 360°!",
		"category": "action",
		"pawn_anim": "backflip",
		"color": "#28dcff",
	},
	{
		"id": "act_breakdance",
		"icon": "🕺",
		"title": "Breakdance",
		"msg": "Putar breakdance di papan!",
		"category": "action",
		"pawn_anim": "breakdance",
		"color": "#ff9e22",
	},
	{
		"id": "act_wave",
		"icon": "👋",
		"title": "Sapa",
		"msg": "Halo semuanya!",
		"category": "action",
		"pawn_anim": "wave",
		"color": "#38e89a",
	},
	{
		"id": "act_victory",
		"icon": "👑",
		"title": "Selebrasi",
		"msg": "Pose juara di arena!",
		"category": "action",
		"pawn_anim": "victory",
		"color": "#ffd84d",
	},
	{
		"id": "act_spin",
		"icon": "🌀",
		"title": "Tornado",
		"msg": "Putaran tornado berkilau!",
		"category": "action",
		"pawn_anim": "spin",
		"color": "#7c5cff",
	},
	{
		"id": "act_cheer",
		"icon": "⭐",
		"title": "Sorak",
		"msg": "Semangat terus!",
		"category": "action",
		"pawn_anim": "cheer",
		"color": "#45e6ff",
	},
	{
		"id": "act_taunt",
		"icon": "😜",
		"title": "Ejek",
		"msg": "Kejar dong kalau bisa!",
		"category": "action",
		"pawn_anim": "taunt",
		"color": "#ff5268",
	},
]

static func _get_singleton(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("/root/" + node_name)
	return null

static func _apply_live_meta(raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	var dlc: Node = _get_singleton("DlcManager")
	if dlc == null or not dlc.has_method("get_item_meta"):
		return out
	var eid: String = String(out.get("id", "")).strip_edges().to_lower()
	var meta: Dictionary = dlc.call("get_item_meta", "emote_" + eid) as Dictionary
	if meta.is_empty():
		return out
	var ov_title: String = String(meta.get("title", meta.get("name", ""))).strip_edges()
	if ov_title != "":
		out["title"] = ov_title
	var ov_icon: String = String(meta.get("icon", "")).strip_edges()
	if ov_icon != "":
		out["icon"] = ov_icon
	var ov_msg: String = String(meta.get("msg", "")).strip_edges()
	if ov_msg != "":
		out["msg"] = ov_msg
	var ov_cat: String = String(meta.get("category", "")).strip_edges().to_lower()
	if ov_cat == "emote" or ov_cat == "throw":
		out["category"] = ov_cat
	var ov_anim: String = String(meta.get("pawn_anim", "")).strip_edges().to_lower()
	if ov_anim != "":
		out["pawn_anim"] = ov_anim
	var ov_col: String = String(meta.get("color", "")).strip_edges()
	if ov_col.begins_with("#") and (ov_col.length() == 7 or ov_col.length() == 9):
		out["color"] = ov_col
	if meta.has("frames"):
		out["frames"] = maxi(1, int(meta["frames"]))
		out["is_gif"] = int(out["frames"]) > 1
	var ov_rar: String = String(meta.get("rarity", "")).strip_edges().to_upper()
	if ov_rar != "":
		out["rarity"] = ov_rar
	if meta.has("scale"):
		out["scale"] = clampf(float(meta["scale"]), 0.25, 3.0)
	if meta.has("hidden"):
		out["hidden"] = bool(meta["hidden"])
	return out

static func list_emotes() -> Array:
	var dlc_out: Array = []
	var builtin_out: Array = []
	var seen: Dictionary = {}

	# Prioritaskan emote/GIF DLC terbaru dari 3D Ludo Studio di baris teratas
	var dlc: Node = _get_singleton("DlcManager")
	var builtin_ids: Dictionary = {}
	for raw_b in BUILTIN_EMOTES:
		builtin_ids[String((raw_b as Dictionary).get("id", ""))] = true

	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_v in pkgs:
			if typeof(p_v) != TYPE_DICTIONARY:
				continue
			var p: Dictionary = p_v as Dictionary
			var pid: String = String(p.get("id", "")).strip_edges().to_lower()
			if not pid.begins_with("emote_"):
				continue
			if not bool(p.get("active", true)):
				continue
			var slug: String = pid.trim_prefix("emote_")
			if slug == "" or seen.has(slug) or builtin_ids.has(slug):
				continue
			seen[slug] = true
			var raw_title: String = String(p.get("title", slug)).strip_edges()
			var desc: String = String(p.get("description", "")).strip_edges()
			var parts: PackedStringArray = raw_title.split(" ", false, 1)
			var icon_s: String = "✨"
			var title_s: String = raw_title
			if parts.size() >= 2 and parts[0].length() <= 6:
				icon_s = parts[0]
				title_s = parts[1]
			var is_throw: bool = desc.to_lower().find("[throw]") >= 0 or desc.to_lower().find("lempar") >= 0
			var dlc_item: Dictionary = _apply_live_meta({
				"id": slug,
				"icon": icon_s,
				"title": title_s,
				"msg": desc.replace("[throw]", "").replace("[THROW]", "").strip_edges() if desc != "" else ("Mengirim %s!" % title_s),
				"category": "throw" if is_throw else "emote",
				"pawn_anim": "taunt" if is_throw else "cheer",
				"color": "#ff6ec7" if is_throw else "#28dcff",
				"is_dlc": true,
			})
			if not bool(dlc_item.get("hidden", false)):
				dlc_out.append(dlc_item)

	for raw in BUILTIN_EMOTES:
		var it: Dictionary = _apply_live_meta(raw as Dictionary)
		var eid: String = String(it["id"])
		it["is_dlc"] = false
		seen[eid] = true
		if not bool(it.get("hidden", false)):
			builtin_out.append(it)

	var out: Array = []
	out.append_array(dlc_out)
	out.append_array(builtin_out)
	return out

static func find_emote(emote_id: String) -> Dictionary:
	var clean: String = emote_id.strip_edges().to_lower()
	for it_v in list_emotes():
		var it: Dictionary = it_v as Dictionary
		if String(it.get("id", "")) == clean:
			return it
	return {}

static func get_lock_info(emote_id: String) -> Dictionary:
	var eid: String = emote_id.strip_edges().to_lower()
	var pkg_id: String = "emote_" + eid
	var rc: Node = _get_singleton("RankingClient")
	if rc != null and rc.has_method("is_cosmetic_owned"):
		if bool(rc.call("is_cosmetic_owned", "dlc_" + pkg_id)) or bool(rc.call("is_cosmetic_owned", pkg_id)):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": "dlc_" + pkg_id}

	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package") and dlc.has_method("get_lock_info"):
		var ov_pkg: Dictionary = dlc.call("get_package", pkg_id) as Dictionary
		if not ov_pkg.is_empty():
			var info: Dictionary = (dlc.call("get_lock_info", pkg_id) as Dictionary).duplicate()
			info["buy_id"] = "dlc_" + pkg_id
			return info

	# Default: semua emote & objek lempar 3D terbuka gratis
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": "dlc_" + pkg_id}

static func all_emotes() -> Array:
	return list_emotes()

static func is_unlocked(emote_id: String) -> bool:
	return bool(get_lock_info(emote_id).get("unlocked", true))
