extends Node
# MabarNet.gd — Klien WebSocket Mabar Room (Android + HTML5 Cross-Play) ke Cloudflare Workers Durable Objects.
# Mendukung: Daftar Room Terbuka (GET /rooms), Buat Room, Gabung Main (termasuk mid-match),
# Mode Spectator (tonton live), & sinkronisasi nama/warna/map real-time.

signal status_changed(status_text: String, is_connected: bool)
signal room_joined(room_code: String, peer_id: int, is_host: bool, is_spectator: bool)
signal roster_updated(peers: Array, spectators: int)
signal room_config_updated(meta: Dictionary)
signal open_rooms_loaded(rooms: Array)
signal match_started(options: Dictionary)
signal packet_received(packet: Dictionary)

const DEFAULT_SERVER_URL: String = "wss://mabar.nufat.id"
const ROOM_CODE_LEN: int = 6   # kode room = 6 angka murni (TDM & Ludo); mode dibedakan server lewat parameter `mode`

var server_url: String = DEFAULT_SERVER_URL
var player_name: String = "Cup Buddy"
var room_code: String = ""
var room_mode: String = ""   # "tdm" | "ludo" (kosong saat offline) — pengganti pembeda awalan kode "LD"
var peer_id: int = 0
var is_host: bool = false
var is_spectator: bool = false
var mabar_role: String = "coop" # "coop" (satu tim dengan host) | "enemy" (tim lawan / rival)
var peers: Array = []
var spectator_count: int = 0

var _ws: WebSocketPeer = null
var _was_open: bool = false
var _http: HTTPRequest = null

var ping_ms: int = -1
var last_rx_ms: int = 0
var last_world_rx_ms: int = 0
var _ping_acc: float = 0.0
var _was_in_room: bool = false
var _had_guest: bool = false
const PING_INTERVAL: float = 2.0

func _ready() -> void:
	set_process(false)
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_rooms_http_done)

func _http_base() -> String:
	return server_url.replace("wss://", "https://").replace("ws://", "http://").trim_suffix("/")

func fetch_open_rooms() -> void:
	if _http == null:
		return
	_http.cancel_request()
	var err: int = _http.request(_http_base() + "/rooms")
	if err != OK:
		open_rooms_loaded.emit([])

func _on_rooms_http_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		open_rooms_loaded.emit([])
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary and parsed.get("rooms") is Array:
		open_rooms_loaded.emit(parsed["rooms"] as Array)
	else:
		open_rooms_loaded.emit([])

# Kode room baru: 6 angka (100000–999999, tanpa angka 0 di depan supaya aman dibaca/disalin).
func generate_room_code() -> String:
	return str(randi_range(100000, 999999))

# Buang semua karakter non-angka, potong maksimal 6 digit (dipakai kolom input kode room).
func digits_only(raw: String) -> String:
	var out: String = ""
	for i in range(raw.length()):
		var u: int = raw.unicode_at(i)
		if u >= 48 and u <= 57:
			out += raw[i]
	return out.substr(0, ROOM_CODE_LEN)

func is_valid_room_code(code: String) -> bool:
	return code.length() == ROOM_CODE_LEN and digits_only(code) == code

func is_online() -> bool:
	return _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN

func connect_room(code: String, pname: String = "", color_idx: int = 0, as_spectator: bool = false, map_id: String = "island", diff_id: String = "normal", role_mode: String = "coop", game_mode: String = "tdm") -> void:
	disconnect_room()
	var clean_code: String = code.strip_edges()
	if not is_valid_room_code(clean_code):
		status_changed.emit("Kode room harus 6 angka (mis. 482915)", false)
		return
	if pname.strip_edges() != "":
		player_name = pname.strip_edges().substr(0, 18)
	room_code = clean_code
	room_mode = "ludo" if game_mode == "ludo" else "tdm"
	peer_id = 0
	is_host = false
	is_spectator = as_spectator
	mabar_role = "enemy" if role_mode == "enemy" else "coop"
	peers.clear()
	spectator_count = 0
	_had_guest = false
	_was_open = false
	ping_ms = -1
	last_rx_ms = 0
	last_world_rx_ms = 0
	_ping_acc = 0.0

	_ws = WebSocketPeer.new()
	var q_name: String = player_name.uri_encode()
	var spec_q: String = "1" if as_spectator else "0"
	var rc: Node = get_node_or_null("/root/RankingClient")
	var uid_s: String = String(rc.get("player_id")) if (rc != null and rc.get("player_id") != null) else ""
	var full_url: String = "%s/room/%s?name=%s&color=%d&spectator=%s&map=%s&diff=%s&role=%s&uid=%s&mode=%s" % [
		server_url.trim_suffix("/"), clean_code, q_name, color_idx, spec_q, map_id.uri_encode(), diff_id.uri_encode(), mabar_role.uri_encode(), uid_s.uri_encode(), room_mode
	]
	var err: int = _ws.connect_to_url(full_url)
	if err != OK:
		_ws = null
		status_changed.emit("Gagal membuka koneksi Mabar", false)
		return
	set_process(true)
	status_changed.emit("Menghubungkan ke Room %s..." % clean_code, false)

func disconnect_room() -> void:
	if _ws != null:
		_ws.close()
		_ws = null
	_was_open = false
	_was_in_room = false
	ping_ms = -1
	last_rx_ms = 0
	last_world_rx_ms = 0
	_ping_acc = 0.0
	room_code = ""
	room_mode = ""
	peer_id = 0
	is_host = false
	is_spectator = false
	mabar_role = "coop"
	peers.clear()
	spectator_count = 0
	_had_guest = false
	set_process(false)
	status_changed.emit("Offline · AI", false)
	roster_updated.emit([], 0)

func send_packet(payload: Dictionary) -> void:
	if not is_online():
		return
	_ws.send_text(JSON.stringify(payload))

func send_room_config(map_id: String, diff_id: String, color_idx: int) -> void:
	if is_online() and is_host:
		send_packet({"t": "room_config", "map": map_id, "diff": diff_id, "pc": color_idx, "hostName": player_name})

func send_start(options: Dictionary) -> void:
	if is_host:
		send_packet({"t": "start", "options": options})

func send_state(pos: Vector3, yaw: float, hp: float) -> void:
	if is_spectator:
		return
	send_packet({"t": "state", "x": snappedf(pos.x, 0.05), "y": snappedf(pos.y, 0.05), "z": snappedf(pos.z, 0.05), "r": snappedf(yaw, 0.05), "hp": int(hp)})

func _process(delta: float) -> void:
	if _ws == null:
		set_process(false)
		return
	_ws.poll()
	var st: int = _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _was_open:
			_was_open = true
			_was_in_room = true
			_ping_acc = 0.0
			status_changed.emit("Terhubung · Room %s" % room_code, true)
			send_packet({"t": "ping", "ts": Time.get_ticks_msec()})
		_ping_acc += delta
		if _ping_acc >= PING_INTERVAL:
			_ping_acc = 0.0
			send_packet({"t": "ping", "ts": Time.get_ticks_msec()})
		while _ws.get_available_packet_count() > 0:
			var raw: String = _ws.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				_handle_packet(parsed as Dictionary)
	elif st == WebSocketPeer.STATE_CLOSED:
		var was_c: bool = _was_open
		_ws = null
		_was_open = false
		ping_ms = -1
		last_rx_ms = 0
		last_world_rx_ms = 0
		_ping_acc = 0.0
		set_process(false)
		peers.clear()
		spectator_count = 0
		roster_updated.emit([], 0)
		status_changed.emit("Terputus dari Room" if was_c else "Room penuh / beda mode / gagal terhubung", false)

func _handle_packet(pkt: Dictionary) -> void:
	last_rx_ms = Time.get_ticks_msec()
	var t: String = String(pkt.get("t", ""))
	if t == "pong":
		var sent_ts: int = int(pkt.get("ts", 0))
		if sent_ts > 0:
			ping_ms = clampi(Time.get_ticks_msec() - sent_ts, 1, 9999)
		return
	if t == "welcome":
		peer_id = int(pkt.get("peerId", 0))
		is_host = bool(pkt.get("isHost", false))
		is_spectator = bool(pkt.get("isSpectator", is_spectator))
		room_code = String(pkt.get("room", room_code))
		room_joined.emit(room_code, peer_id, is_host, is_spectator)
		var role_txt: String = "SPECTATOR" if is_spectator else ("HOST" if is_host else "PEMAIN #%d" % peer_id)
		status_changed.emit("Room %s · %s" % [room_code, role_txt], true)
		var meta: Variant = pkt.get("meta", {})
		if meta is Dictionary and not (meta as Dictionary).is_empty():
			var srv_mode: String = String((meta as Dictionary).get("mode", ""))
			if srv_mode != "":
				room_mode = srv_mode
			room_config_updated.emit(meta as Dictionary)
	elif t == "roster":
		var arr: Variant = pkt.get("peers", [])
		spectator_count = int(pkt.get("spectators", 0))
		if arr is Array:
			peers = arr
			if peers.size() >= 2:
				_had_guest = true
			for m in peers:
				if m is Dictionary and int(m.get("peerId", -1)) == peer_id and peer_id > 0:
					is_host = bool(m.get("isHost", is_host))
			roster_updated.emit(peers, spectator_count)
	elif t == "room_config":
		var meta2: Variant = pkt.get("meta", {})
		if meta2 is Dictionary:
			room_config_updated.emit(meta2 as Dictionary)
	elif t == "start":
		var opts: Variant = pkt.get("options", {})
		match_started.emit(opts if opts is Dictionary else {})
	else:
		if t == "world":
			last_world_rx_ms = Time.get_ticks_msec()
		packet_received.emit(pkt)

func get_connection_health() -> Dictionary:
	if not is_online():
		return {
			"visible": _was_in_room,
			"online": false,
			"level": "disconnected",
			"ping_ms": -1,
			"label": "KONEKSI TERPUTUS",
		}
	var role_tag: String = "HOST" if is_host else ("SPEC" if is_spectator else "SYNC")
	if not is_host and last_world_rx_ms > 0:
		var age_ms: int = Time.get_ticks_msec() - last_world_rx_ms
		if age_ms > 2500:
			return {
				"visible": true,
				"online": true,
				"level": "stale",
				"ping_ms": ping_ms,
				"label": "HOST LAG · %.1fs" % (float(age_ms) / 1000.0),
			}
	var lvl: String = "good"
	var p_cnt: int = maxi(1, peers.size())
	var host_ai_drop: bool = is_host and p_cnt == 1 and _had_guest
	var host_tag: String = ("HOST · 1P (AI)" if host_ai_drop else ("HOST · %dP" % p_cnt)) if is_host else role_tag
	var lbl: String = "%s · ..." % host_tag
	if ping_ms >= 0:
		lbl = "%s · %dms" % [host_tag, ping_ms]
		if ping_ms < 120:
			lvl = "good"
		elif ping_ms < 260:
			lvl = "warn"
		else:
			lvl = "bad"
	if host_ai_drop and lvl == "good":
		lvl = "warn"
	return {
		"visible": true,
		"online": true,
		"level": lvl,
		"ping_ms": ping_ms,
		"label": lbl,
	}
