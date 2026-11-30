extends RefCounted
# Loc.gd — Helper lokalisasi multi-bahasa modular (JSON-based, zero external dependency).
# Penggunaan:
#   Loc.t("menu.play", "MAIN ▶")
#   Loc.f("hud.respawn", [role, sec], "⏳ RESPAWN %s · %ds")
#   Loc.set_lang("en") / Loc.cycle_lang()

const SUPPORTED: Array = ["id", "en", "ms", "es", "pt"]
const LABELS: Dictionary = {
	"id": "🌐 ID",
	"en": "🌐 EN",
	"ms": "🌐 MS",
	"es": "🌐 ES",
	"pt": "🌐 PT",
}
const CFG_PATH: String = "user://settings.cfg"

static var _initialized: bool = false
static var _lang: String = "id"
static var _dicts: Dictionary = {}   # lang_code -> Dictionary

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

static func _ensure_dict(code: String) -> void:
	if _dicts.has(code):
		return
	var path: String = "res://locales/%s.json" % code
	if not FileAccess.file_exists(path):
		_dicts[code] = {}
		return
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	_dicts[code] = parsed if (parsed is Dictionary) else {}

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
