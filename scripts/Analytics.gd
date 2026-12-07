extends Node
# Analytics.gd — Autoload jembatan Firebase Analytics (Android) untuk The Cup Tip / 3D Ludo.
# - Di Android dengan kredensial Firebase terpasang (lihat android_plugin_firebase/): event
#   terkirim ke Firebase Analytics asli.
# - Di Web/Desktop, atau saat kredensial belum dipasang di CI (lihat build-apk.yml), semua
#   panggilan di sini diam saja (no-op aman) — tidak pernah membuat game crash atau nge-lag.
# - Lihat android_plugin_firebase/src/main/java/.../CupTipFirebaseAnalytics.java untuk catatan
#   penting: event eksplisit (log_event) selalu andal; event otomatis Firebase (first_open,
#   session_start, screen_view) TIDAK dijamin karena kita tidak memakai google-services.json.

var _plugin: Object = null

func _ready() -> void:
	if Engine.has_singleton("CupTipFirebaseAnalytics"):
		_plugin = Engine.get_singleton("CupTipFirebaseAnalytics")
		if _plugin != null:
			_plugin.call("initialize")

func is_available() -> bool:
	return _plugin != null and bool(_plugin.call("isReady"))

# params: Dictionary datar (string/int/float/bool), opsional. Nama event sebaiknya snake_case,
# maks 40 karakter, sesuai batasan Firebase (tidak divalidasi di sini — jaga agar singkat & jelas).
func log_event(name: String, params: Dictionary = {}) -> void:
	if _plugin == null:
		return
	var json: String = JSON.stringify(params) if not params.is_empty() else ""
	_plugin.call("logEvent", name, json)

func set_user_property(name: String, value: String) -> void:
	if _plugin == null:
		return
	_plugin.call("setUserProperty", name, value)

func set_user_id(id: String) -> void:
	if _plugin == null:
		return
	_plugin.call("setUserId", id)
