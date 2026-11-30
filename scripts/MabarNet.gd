extends Node
# MabarNet.gd — Klien WebSocket Mabar Room (Android + HTML5 Cross-Play) ke Cloudflare Workers Durable Objects.
# Mengelola koneksi room (Buat Room / Gabung Kode Room), daftar 4 pemain (roster), sinyal mulai match,
# dan relay paket posisi/tembakan secara ringan.

signal status_changed(status_text: String, is_connected: bool)
signal room_joined(room_code: String, peer_id: int, is_host: bool)
signal roster_updated(peers: Array)
signal match_started(options: Dictionary)
signal packet_received(packet: Dictionary)

# Ganti URL ini setelah `wrangler deploy` (mis. wss://mabar.nufat.id atau wss://thecuptip-mabar.<akun>.workers.dev)
const DEFAULT_SERVER_URL: String = "wss://thecuptip-mabar.nufat17.workers.dev"

var server_url: String = DEFAULT_SERVER_URL
var room_code: String = ""
var peer_id: int = 0
var is_host: bool = false
var peers: Array = []

var _ws: WebSocketPeer = null
var _was_open: bool = false

func _ready() -> void:
	set_process(false)

func generate_room_code() -> String:
	var chars: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var code: String = "C"
	for _i in range(4):
		code += chars[randi() % chars.length()]
	return code

func is_online() -> bool:
	return _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN

func connect_room(code: String, player_name: String = "Cup Buddy", color_idx: int = 0) -> void:
	disconnect_room()
	var clean_code: String = code.strip_edges().to_upper()
	if clean_code.length() < 4:
		status_changed.emit("Kode room minimal 4 karakter", false)
		return
	room_code = clean_code
	peer_id = 0
	is_host = false
	peers.clear()
	_was_open = false

	_ws = WebSocketPeer.new()
	var q_name: String = player_name.uri_encode()
	var full_url: String = "%s/room/%s?name=%s&color=%d" % [server_url.trim_suffix("/"), clean_code, q_name, color_idx]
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
	room_code = ""
	peer_id = 0
	is_host = false
	peers.clear()
	set_process(false)
	status_changed.emit("Offline · AI", false)
	roster_updated.emit([])

func send_packet(payload: Dictionary) -> void:
	if not is_online():
		return
	_ws.send_text(JSON.stringify(payload))

func send_profile(player_name: String, color_idx: int) -> void:
	send_packet({"t": "profile", "name": player_name, "color": color_idx})

func send_start(options: Dictionary) -> void:
	if is_host:
		send_packet({"t": "start", "options": options})

func send_state(pos: Vector3, yaw: float, hp: float) -> void:
	send_packet({"t": "state", "x": snappedf(pos.x, 0.05), "y": snappedf(pos.y, 0.05), "z": snappedf(pos.z, 0.05), "r": snappedf(yaw, 0.05), "hp": int(hp)})

func _process(_delta: float) -> void:
	if _ws == null:
		set_process(false)
		return
	_ws.poll()
	var st: int = _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _was_open:
			_was_open = true
			status_changed.emit("Terhubung · Room %s" % room_code, true)
		while _ws.get_available_packet_count() > 0:
			var raw: String = _ws.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				_handle_packet(parsed as Dictionary)
	elif st == WebSocketPeer.STATE_CLOSED:
		var was_c: bool = _was_open
		_ws = null
		_was_open = false
		set_process(false)
		peers.clear()
		roster_updated.emit([])
		status_changed.emit("Terputus dari Room" if was_c else "Server Mabar belum aktif / gagal konek", false)

func _handle_packet(pkt: Dictionary) -> void:
	var t: String = String(pkt.get("t", ""))
	if t == "welcome":
		peer_id = int(pkt.get("peerId", 1))
		is_host = bool(pkt.get("isHost", false))
		room_code = String(pkt.get("room", room_code))
		room_joined.emit(room_code, peer_id, is_host)
		status_changed.emit("Room %s · %s" % [room_code, "HOST" if is_host else "TAMU"], true)
	elif t == "roster":
		var arr: Variant = pkt.get("peers", [])
		if arr is Array:
			peers = arr
			for m in peers:
				if m is Dictionary and int(m.get("peerId", -1)) == peer_id:
					is_host = bool(m.get("isHost", is_host))
			roster_updated.emit(peers)
	elif t == "start":
		var opts: Variant = pkt.get("options", {})
		match_started.emit(opts if opts is Dictionary else {})
	else:
		packet_received.emit(pkt)
