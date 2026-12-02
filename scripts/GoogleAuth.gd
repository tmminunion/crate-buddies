extends Node
# GoogleAuth.gd — Login akun Google (autoload). Mengamankan data pemain (VP, item, progres musim) lintas perangkat.
# Alur: plugin Android "CupTipGoogleSignIn" (Credential Manager) -> ID token Google -> POST /api/auth -> token sesi + player_id.
# Pemain TAMU tetap bisa main tanpa login; saat login pertama, ID tamu dipertahankan (progres ikut).
# Di perangkat tanpa plugin (desktop / build lama) semua fungsi aman: tombol login disembunyikan.

signal sign_in_finished(ok: bool, message: String)
signal state_changed

const SAVE_PATH: String = "user://google_auth.json"
const PLUGIN_NAME: String = "CupTipGoogleSignIn"

var token: String = ""
var expires: int = 0
var display_name: String = ""
var email_masked: String = ""

var _plugin: Object = null
var _http: HTTPRequest = null
var _busy: bool = false
var _stage: String = ""
var _probe: HTTPRequest = null
var _login_ready: bool = false   # server sudah mengaktifkan login Google (env terpasang)

func _ready() -> void:
	_load()
	_http = HTTPRequest.new()
	_http.timeout = 20.0
	_http.accept_gzip = false
	add_child(_http)
	_http.request_completed.connect(_on_http_done)
	if Engine.has_singleton(PLUGIN_NAME):
		_plugin = Engine.get_singleton(PLUGIN_NAME)
		if _plugin.has_signal("id_token_received"):
			_plugin.connect("id_token_received", _on_id_token)
		if _plugin.has_signal("sign_in_failed"):
			_plugin.connect("sign_in_failed", _on_plugin_failed)
		# Tombol login baru tampil bila server sudah mengaktifkan login Google
		_probe = HTTPRequest.new()
		_probe.timeout = 10.0
		_probe.accept_gzip = false
		add_child(_probe)
		_probe.request_completed.connect(_on_probe_done)
		_probe.request(_base_url() + "/api/auth")

func retry_probe() -> void:
	if _plugin != null and not _login_ready and _probe != null:
		if _probe.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
			_probe.request(_base_url() + "/api/auth")

func plugin_available() -> bool:
	return _plugin != null

func login_ready() -> bool:
	return _plugin != null and _login_ready

func _on_probe_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary and String((parsed as Dictionary).get("web_client_id", "")) != "":
		_login_ready = true
		state_changed.emit()

func is_linked() -> bool:
	return token != "" and (expires <= 0 or expires > int(Time.get_unix_time_from_system()))

func is_busy() -> bool:
	return _busy

func auth_headers() -> PackedStringArray:
	if is_linked():
		return PackedStringArray(["Authorization: Bearer " + token])
	return PackedStringArray()

func _base_url() -> String:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and "base_url" in rc:
		return String(rc.base_url)
	return "https://thecuptip.nufat.id"

func sign_in() -> void:
	if _busy:
		return
	if _plugin == null:
		sign_in_finished.emit(false, "Login Google hanya tersedia di aplikasi Android.")
		return
	_busy = true
	_stage = "config"
	state_changed.emit()
	# Web Client ID diambil dari server (tidak ditanam di APK), sekaligus memastikan login memang aktif di server.
	var err: int = _http.request(_base_url() + "/api/auth")
	if err != OK:
		_finish(false, "Tidak bisa menghubungi server.")

func _on_http_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_finish(false, "Koneksi gagal. Coba lagi.")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	var d: Dictionary = parsed as Dictionary if parsed is Dictionary else {}
	if _stage == "config":
		var cid: String = String(d.get("web_client_id", "")).strip_edges()
		if code != 200 or cid == "":
			_finish(false, "Login Google belum aktif di server.")
			return
		_stage = "plugin"
		_plugin.call("signIn", cid)
		return
	if _stage == "auth":
		if code != 200 or not bool(d.get("ok", false)):
			_finish(false, "Login ditolak server (%s)." % String(d.get("error", str(code))))
			return
		token = String(d.get("token", ""))
		expires = int(d.get("expires", 0))
		display_name = String(d.get("name", ""))
		email_masked = String(d.get("email_masked", ""))
		_save()
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null and rc.has_method("on_account_linked"):
			rc.on_account_linked(String(d.get("player_id", "")), bool(d.get("restored", false)))
		var msg: String = "Data dipulihkan dari akun Google." if bool(d.get("restored", false)) else "Akun Google tertaut. Data kamu aman."
		_finish(true, msg)

func _on_id_token(id_token: String) -> void:
	if not _busy or _stage != "plugin":
		return
	_stage = "auth"
	var rc: Node = get_node_or_null("/root/RankingClient")
	var guest_pid: String = String(rc.player_id) if (rc != null and "player_id" in rc) else ""
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err: int = _http.request(_base_url() + "/api/auth", headers, HTTPClient.METHOD_POST, JSON.stringify({
		"action": "google",
		"id_token": id_token,
		"guest_player_id": guest_pid,
	}))
	if err != OK:
		_finish(false, "Tidak bisa menghubungi server.")

func _on_plugin_failed(message: String) -> void:
	if _busy:
		_finish(false, message if message != "" else "Login dibatalkan.")

func _finish(ok: bool, message: String) -> void:
	_busy = false
	_stage = ""
	state_changed.emit()
	sign_in_finished.emit(ok, message)

func sign_out() -> void:
	token = ""
	expires = 0
	display_name = ""
	email_masked = ""
	_save()
	if _plugin != null and _plugin.has_method("signOut"):
		_plugin.call("signOut")
	state_changed.emit()

func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"token": token, "expires": expires, "name": display_name, "email_masked": email_masked}))

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		token = String(d.get("token", ""))
		expires = int(d.get("expires", 0))
		display_name = String(d.get("name", ""))
		email_masked = String(d.get("email_masked", ""))
