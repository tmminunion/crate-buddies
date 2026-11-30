extends RefCounted
# Loc.gd — Sistem lokalisasi multi-bahasa modular (8 bahasa global: ID, EN, MS, ES, PT, FR, DE, VI).
# Mendukung:
#   - Loc.t(key, fallback) / Loc.f(key, args, fallback) : terjemahan berbasis key JSON
#   - Loc.tr_text(raw)                                  : terjemahan otomatis frasa/banner/judul dinamis
#   - Loc.translate_tree(root)                          : terjemahan live seluruh UI Control (reversibel via meta _loc_src)
#   - Auto-deteksi OS.get_locale_language() + simpan permanen di user://settings.cfg

const SUPPORTED: Array = ["id", "en", "ms", "es", "pt", "fr", "de", "vi"]
const LABELS: Dictionary = {
	"id": "🌐 ID",
	"en": "🌐 EN",
	"ms": "🌐 MS",
	"es": "🌐 ES",
	"pt": "🌐 PT",
	"fr": "🌐 FR",
	"de": "🌐 DE",
	"vi": "🌐 VI",
}
const CFG_PATH: String = "user://settings.cfg"

static var _initialized: bool = false
static var _lang: String = "id"
static var _dicts: Dictionary = {}      # lang_code -> Dictionary (keys)
static var _phrases: Dictionary = {}    # lang_code -> Dictionary (id_text -> translated_text)

static func ensure_init() -> void:
	if _initialized:
		return
	_initialized = true
	var saved: String = _load_saved_lang()
	if saved != "" and saved in SUPPORTED:
		_lang = saved
	else:
		var sys_l: String = OS.get_locale_language().to_lower()
		_lang = sys_l if sys_l in SUPPORTED else "en"
	_ensure_dict("id")
	_ensure_dict("en")
	_ensure_dict(_lang)

static func get_lang() -> String:
	ensure_init()
	return _lang

static func lang_label() -> String:
	ensure_init()
	return String(LABELS.get(_lang, "🌐 " + _lang.to_upper()))

static func set_lang(code: String) -> void:
	ensure_init()
	var c: String = code.to_lower()
	if not (c in SUPPORTED):
		c = "en"
	_lang = c
	_ensure_dict(_lang)
	_save_lang(_lang)

static func cycle_lang() -> String:
	ensure_init()
	var idx: int = SUPPORTED.find(_lang)
	var nxt: String = String(SUPPORTED[(idx + 1) % SUPPORTED.size()])
	set_lang(nxt)
	return nxt

static func t(key: String, fallback: String = "") -> String:
	ensure_init()
	var d: Dictionary = _dicts.get(_lang, {})
	if d.has(key):
		return String(d[key])
	var den: Dictionary = _dicts.get("en", {})
	if den.has(key):
		return String(den[key])
	var did: Dictionary = _dicts.get("id", {})
	if did.has(key):
		return String(did[key])
	return fallback if fallback != "" else key

static func f(key: String, args: Array, fallback: String = "") -> String:
	var tmpl: String = t(key, fallback)
	if args.is_empty():
		return tmpl
	return tmpl % args

# Terjemahkan teks mentah (judul lobi, tombol, banner in-game) berdasarkan kamus frasa + substitusi kata kunci.
static func tr_text(raw: String) -> String:
	ensure_init()
	if raw == "" or _lang == "id":
		return raw
	var pmap: Dictionary = _phrases.get(_lang, {})
	if pmap.has(raw):
		return String(pmap[raw])
	var p_en: Dictionary = _phrases.get("en", {})
	if p_en.has(raw) and _lang == "en":
		return String(p_en[raw])
	# Substitusi kata kunci terstruktur untuk teks dinamis (judul kemenangan, banner aksi, tombol MULAI ...)
	var out: String = raw
	var tokens: Array = _dicts.get(_lang, {}).get("_tokens", [])
	if tokens.is_empty():
		tokens = _dicts.get("en", {}).get("_tokens", [])
	for pair in tokens:
		if pair is Array and pair.size() == 2:
			var src: String = String(pair[0])
			var dst: String = String(pair[1])
			if src != "" and out.contains(src):
				out = out.replace(src, dst)
	return out

# Terjemahkan seluruh pohon Control (Label & Button) secara live & reversibel.
static func translate_tree(root: Node) -> void:
	ensure_init()
	if root == null or not is_instance_valid(root):
		return
	if root is Label:
		var lb: Label = root
		var src: String = String(lb.get_meta("_loc_src")) if lb.has_meta("_loc_src") else lb.text
		if not lb.has_meta("_loc_src"):
			lb.set_meta("_loc_src", src)
		if src != "":
			lb.text = tr_text(src)
	elif root is Button:
		var bt: Button = root
		var src_b: String = String(bt.get_meta("_loc_src")) if bt.has_meta("_loc_src") else bt.text
		if not bt.has_meta("_loc_src"):
			bt.set_meta("_loc_src", src_b)
		if src_b != "":
			bt.text = tr_text(src_b)
	for ch in root.get_children():
		translate_tree(ch)

static func _ensure_dict(code: String) -> void:
	if _dicts.has(code):
		return
	var path: String = "res://locales/%s.json" % code
	if not FileAccess.file_exists(path):
		_dicts[code] = {}
		_phrases[code] = {}
		return
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		_dicts[code] = parsed
		_phrases[code] = parsed.get("_phrases", {}) if (parsed.get("_phrases", {}) is Dictionary) else {}
	else:
		_dicts[code] = {}
		_phrases[code] = {}

static func _load_saved_lang() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		return String(cfg.get_value("i18n", "lang", ""))
	return ""

static func _save_lang(code: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG_PATH)
	cfg.set_value("i18n", "lang", code)
	cfg.save(CFG_PATH)
