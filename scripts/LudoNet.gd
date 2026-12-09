extends RefCounted
# LudoNet.gd — pembungkus protokol Mabar untuk mode Ludo (LM1 di modes/ludo/LUDO_MABAR_PLAN.md).
# Tidak mengubah gameplay. Berdiri di atas autoload MabarNet (relay WebSocket host-authoritative):
#  - bentuk, kirim, dan VALIDASI paket `ludo_*`
#  - antrean paket masuk (diproses LudoMode saat fase lokal siap)
#  - pemetaan peer -> tim (diisi lobi, LM2)
#
# Pemakaian (di LudoMode):
#   const LudoNetScript = preload("res://scripts/LudoNet.gd")
#   var net = LudoNetScript.new()
#   net.attach(get_node("/root/MabarNet"))
#   net.set_assignment({1: 0, 2: 2})        # peerId -> indeks tim (0..3)
#   ...
#   var pkt: Dictionary = net.pop_for("wait_roll")   # {} bila belum ada yang cocok
#
# Paket (t) — arah mengikuti rencana:
#   ludo_roll_req  tamu -> host   {team}
#   ludo_roll      host -> semua  {team, val}
#   ludo_pick_req  tamu -> host   {team, pawn}
#   ludo_pick      host -> semua  {team, pawn}
#   ludo_ai        host -> semua  {team}
#   ludo_end       host -> semua  {placements: [team,...]}

signal ludo_packet(pkt: Dictionary)
signal skin_received(team_idx: int, pawn_id: String, dice_id: String, flag_id: String)
signal emote_received(team_idx: int, kind: String)
signal gmode_received(state: Dictionary)

const ROOM_CODE_LEN: int = 6   # kode room = 6 angka (sama dengan TDM); room Ludo dibedakan server lewat `mode=ludo`
const T_ROLL_REQ: String = "ludo_roll_req"
const T_ROLL: String = "ludo_roll"
const T_PICK_REQ: String = "ludo_pick_req"
const T_PICK: String = "ludo_pick"
const T_AI: String = "ludo_ai"
const T_END: String = "ludo_end"
const T_SKIN: String = "ludo_skin"
const T_EMOTE: String = "ludo_emote"
const T_GMODE: String = "ludo_gmode"

const HOST_ONLY: Array = ["ludo_roll", "ludo_pick", "ludo_ai", "ludo_end", "ludo_gmode"]   # hanya sah bila dikirim host
const GUEST_REQ: Array = ["ludo_roll_req", "ludo_pick_req"]                  # permintaan pemain; host yang memutuskan
const MAX_QUEUE: int = 64

var net: Node = null                    # MabarNet
var _queue: Array = []                  # paket valid, urut kedatangan
var _assign: Dictionary = {}            # peerId (int) -> tim (int)
var dropped_invalid: int = 0            # hitungan paket ditolak (untuk debug)

# ---------------------------------------------------------------- koneksi
func attach(mabar: Node) -> void:
	detach()
	net = mabar
	if net != null and net.has_signal("packet_received") and not net.packet_received.is_connected(_on_packet):
		net.packet_received.connect(_on_packet)

func detach() -> void:
	if net != null and is_instance_valid(net) and net.has_signal("packet_received") and net.packet_received.is_connected(_on_packet):
		net.packet_received.disconnect(_on_packet)
	net = null
	_queue.clear()

func is_online() -> bool:
	return net != null and is_instance_valid(net) and bool(net.call("is_online"))

func is_host() -> bool:
	return net != null and is_instance_valid(net) and bool(net.get("is_host"))

func my_peer() -> int:
	return int(net.get("peer_id")) if (net != null and is_instance_valid(net)) else 0

# peerId milik host dari roster terakhir (0 bila belum diketahui)
func host_peer() -> int:
	if net == null or not is_instance_valid(net):
		return 0
	for m in (net.get("peers") as Array):
		if m is Dictionary and bool(m.get("isHost", false)):
			return int(m.get("peerId", 0))
	return 0

# ---------------------------------------------------------------- kode room
static func make_room_code() -> String:
	return str(randi_range(100000, 999999))

# true bila `code` berbentuk 6 angka. (Mode room Ludo/TDM TIDAK bisa dibaca dari kode — pakai MabarNet.room_mode.)
static func is_valid_code(code: String) -> bool:
	var c: String = code.strip_edges()
	if c.length() != ROOM_CODE_LEN:
		return false
	for i in range(c.length()):
		var u: int = c.unicode_at(i)
		if u < 48 or u > 57:
			return false
	return true

# ---------------------------------------------------------------- pemetaan peer -> tim
func set_assignment(peer_to_team: Dictionary) -> void:
	_assign.clear()
	for k in peer_to_team.keys():
		_assign[int(k)] = int(peer_to_team[k])

func team_of_peer(peer: int) -> int:
	return int(_assign.get(peer, -1))

func peer_of_team(team: int) -> int:
	for k in _assign.keys():
		if int(_assign[k]) == team:
			return int(k)
	return 0

# ---------------------------------------------------------------- kirim (tervalidasi)
func send_roll_req(team: int) -> bool:
	return _send({"t": T_ROLL_REQ, "team": team})

func send_roll(team: int, val: int, idx: int = -1, proof: int = 0) -> bool:
	var pkt: Dictionary = {"t": T_ROLL, "team": team, "val": val}
	if idx >= 0:
		pkt["idx"] = idx
		pkt["proof"] = proof
	return _send(pkt)

func send_pick_req(team: int, pawn: int) -> bool:
	return _send({"t": T_PICK_REQ, "team": team, "pawn": pawn})

func send_pick(team: int, pawn: int) -> bool:
	return _send({"t": T_PICK, "team": team, "pawn": pawn})

func send_ai(team: int) -> bool:
	return _send({"t": T_AI, "team": team})

func send_end(placements: Array) -> bool:
	return _send({"t": T_END, "placements": placements})

func send_emote(team: int, kind: String) -> bool:
	return _send({"t": T_EMOTE, "team": team, "kind": kind.strip_edges().substr(0, 32)})

func send_skin(team: int, pawn_id: String, dice_id: String, flag_id: String = "") -> bool:
	return _send({"t": T_SKIN, "team": team, "pawn_id": pawn_id.strip_edges().substr(0, 48), "dice_id": dice_id.strip_edges().substr(0, 48), "flag_id": flag_id.strip_edges().substr(0, 48)})

func send_gmode(state: Dictionary) -> bool:
	return _send({"t": T_GMODE, "state": state})

func _send(pkt: Dictionary) -> bool:
	if not is_online():
		return false
	var t: String = String(pkt.get("t", ""))
	if HOST_ONLY.has(t) and not is_host():
		push_warning("LudoNet: hanya host yang boleh mengirim " + t)
		return false
	if validate_shape(pkt) != "":
		push_warning("LudoNet: paket keluar tidak valid: " + t)
		return false
	net.call("send_packet", pkt)
	return true

# ---------------------------------------------------------------- validasi
# kembalikan "" bila bentuk paket benar, selain itu alasan penolakan
static func validate_shape(pkt: Dictionary) -> String:
	var t: String = String(pkt.get("t", ""))
	match t:
		T_ROLL_REQ, T_AI:
			if not _int_in(pkt.get("team"), 0, 3):
				return "team"
		T_ROLL:
			if not _int_in(pkt.get("team"), 0, 3):
				return "team"
			if not _int_in(pkt.get("val"), 1, 6):
				return "val"
		T_PICK_REQ, T_PICK:
			if not _int_in(pkt.get("team"), 0, 3):
				return "team"
			if not _int_in(pkt.get("pawn"), 0, 3):
				return "pawn"
		T_END:
			var pl = pkt.get("placements")
			if not (pl is Array) or (pl as Array).size() < 1 or (pl as Array).size() > 4:
				return "placements"
			for x in (pl as Array):
				if not _int_in(x, 0, 3):
					return "placements"
		T_SKIN, T_EMOTE:
			if not _int_in(pkt.get("team"), 0, 3):
				return "team"
		T_GMODE:
			if not (pkt.get("state") is Dictionary):
				return "state"
		_:
			return "t"
	return ""

static func _int_in(v, lo: int, hi: int) -> bool:
	if not (v is int or v is float):
		return false
	var f: float = float(v)
	return f == floorf(f) and f >= float(lo) and f <= float(hi)

# otorisasi pengirim paket masuk (field `from` diisi server)
func is_authorized(pkt: Dictionary) -> bool:
	var t: String = String(pkt.get("t", ""))
	var from_peer: int = int(pkt.get("from", 0))
	if HOST_ONLY.has(t):
		var hp: int = host_peer()
		return hp > 0 and from_peer == hp
	if t == T_SKIN or t == T_EMOTE:
		return team_of_peer(from_peer) == int(pkt.get("team", -2))
	if GUEST_REQ.has(t):
		# permintaan hanya diproses host, dan pengirim harus pemilik tim yang disebut
		if not is_host():
			return false
		return team_of_peer(from_peer) == int(pkt.get("team", -2))
	return false

# ---------------------------------------------------------------- antrean masuk
func _on_packet(pkt: Dictionary) -> void:
	var t: String = String(pkt.get("t", ""))
	if not t.begins_with("ludo_"):
		return
	if validate_shape(pkt) != "" or not is_authorized(pkt):
		dropped_invalid += 1
		return
	if t == T_SKIN:
		skin_received.emit(int(pkt.get("team", -1)), String(pkt.get("pawn_id", "")), String(pkt.get("dice_id", "")), String(pkt.get("flag_id", "")))
		return
	if t == T_EMOTE:
		emote_received.emit(int(pkt.get("team", -1)), String(pkt.get("kind", "")))
		return
	if t == T_GMODE:
		gmode_received.emit(pkt.get("state", {}) as Dictionary)
		return
	if _queue.size() >= MAX_QUEUE:
		_queue.pop_front()
	_queue.append(pkt)
	ludo_packet.emit(pkt)

func has_packets() -> bool:
	return not _queue.is_empty()

func queue_size() -> int:
	return _queue.size()

func clear_queue() -> void:
	_queue.clear()

# Ambil paket tertua yang bisa diproses pada fase lokal saat ini; {} bila tidak ada.
# phase: "wait_roll" | "choose_pawn" | lainnya ("rolling", "moving", ... → hanya paket yang boleh kapan saja)
# Paket ludo_ai dan ludo_end boleh diproses kapan saja. Paket lain menunggu fasenya (aturan 3 di rencana).
func pop_for(phase: String) -> Dictionary:
	for i in range(_queue.size()):
		var t: String = String(_queue[i].get("t", ""))
		var ok: bool = false
		match t:
			T_AI, T_END:
				ok = true
			T_ROLL, T_ROLL_REQ:
				ok = phase == "wait_roll"
			T_PICK, T_PICK_REQ:
				ok = phase == "choose_pawn"
		if ok:
			var pkt: Dictionary = _queue[i]
			_queue.remove_at(i)
			return pkt
	return {}
