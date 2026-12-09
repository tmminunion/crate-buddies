extends RefCounted
# LudoSync.gd — Modul sinkronisasi Online Mabar terisolasi untuk LudoMode.gd (Host = Single Source of Truth).
# Mengikuti pola modular MabarSync.gd di TDM:
#  - Jalur OFFLINE 100% tidak tersentuh: saat online == false, semua helper pasif.
#  - Lockstep keputusan di atas LudoNet.gd (MabarNet WebSocket relay):
#      * Hanya HOST menentukan angka dadu, menjalankan AI, dan menjalankan timer auto-roll/auto-pick.
#      * Tamu mengirim permintaan (`ludo_roll_req` / `ludo_pick_req`) lalu menunggu keputusan resmi Host
#        (`ludo_roll` / `ludo_pick`), diantrekan aman sesuai fase animasi lokal (`pop_for(phase)`).
#      * Jika pemain keluar/terputus, Host mengambil alih timnya dengan AI & menyiarkan `ludo_ai`.
#      * Akhir laga menyiarkan `ludo_end` & tiap klien mencatat ranking dengan `match_id = <token>:<player_id>`.

const LudoNetScript = preload("res://scripts/LudoNet.gd")

signal peer_left_team(team_idx: int, peer_name: String)
signal connection_lost
signal peer_skin_received(team_idx: int, pawn_id: String, dice_id: String, flag_id: String)
signal peer_emote_received(team_idx: int, kind: String)
signal peer_gmode_received(state: Dictionary)

var _net = null                          # LudoNet (RefCounted)
var _mabar: Node = null                  # autoload /root/MabarNet
var _online: bool = false
var _is_host: bool = false
var _my_peer: int = 0
var _host_peer: int = 0
var _host_team: int = 0                  # indeks tim Ludo (0..3) milik Host
var _my_team: int = 0                    # indeks tim Ludo (0..3) milik pemain lokal
var _match_token: String = ""
var _shared_token: bool = false          # token dikirim Host (sama di semua klien)
var _team_uid: Dictionary = {}           # Ludo team (0..3) -> player_id akun (manusia)
var _host_left: bool = false              # Host keluar dari room saat match berjalan
var _quit_teams: Dictionary = {}         # Ludo team (0..3) -> true bila keluar sebelum finis

var _peer_to_team: Dictionary = {}       # peerId (int) -> Ludo team (0..3)
var _team_to_peer: Dictionary = {}       # Ludo team (0..3) -> peerId (int)
var _peer_names: Dictionary = {}         # peerId (int) -> nama tampilan
var _ai_taken_over: Dictionary = {}      # Ludo team (0..3) -> true bila peer putus & diambil alih AI

var pending_roll_req: bool = false       # tamu sudah kirim ludo_roll_req, tunggu ludo_roll
var pending_pick_req: bool = false       # tamu sudah kirim ludo_pick_req, tunggu ludo_pick
var remote_end_placements: Array = []    # urutan tim resmi dari paket ludo_end Host (opsional)

# ---------------------------------------------------------------- lifecycle
func setup(mabar_cfg: Dictionary, team_color_to_ludo: Array, mabar_net: Node) -> bool:
	teardown()
	if mabar_cfg.is_empty() or mabar_net == null or not is_instance_valid(mabar_net):
		return false
	if not bool(mabar_net.call("is_online")):
		return false

	_mabar = mabar_net
	_online = true
	var net_role: String = String(mabar_cfg.get("net_role", ""))
	_is_host = (net_role == "host") if net_role != "" else bool(mabar_net.get("is_host"))
	_my_peer = int(mabar_cfg.get("my_peer", int(mabar_net.get("peer_id"))))
	_host_peer = int(mabar_cfg.get("host_peer", 0))

	# Ambil nama pemain dari payload host + fallback roster MabarNet live
	var raw_names = mabar_cfg.get("peer_names", {})
	if raw_names is Dictionary:
		for k in (raw_names as Dictionary).keys():
			_peer_names[int(k)] = String((raw_names as Dictionary)[k]).strip_edges()
	var live_peers = mabar_net.get("peers")
	if live_peers is Array:
		for p in (live_peers as Array):
			if p is Dictionary:
				var pid: int = int(p.get("peerId", 0))
				if pid > 0:
					if not _peer_names.has(pid) or String(_peer_names[pid]) == "":
						_peer_names[pid] = String(p.get("name", "Player %d" % pid)).strip_edges()
					if _host_peer <= 0 and bool(p.get("isHost", false)):
						_host_peer = pid

	# Konversi peta peer -> warna TeamColors (dari LudoMabar) ke indeks tim Ludo (0..3)
	var raw_peers = mabar_cfg.get("peers", {})
	if raw_peers is Dictionary:
		for k in (raw_peers as Dictionary).keys():
			var pid: int = int(k)
			var tc_idx: int = clampi(int((raw_peers as Dictionary)[k]), 0, team_color_to_ludo.size() - 1)
			var ludo_t: int = int(team_color_to_ludo[tc_idx])
			_peer_to_team[pid] = ludo_t
			_team_to_peer[ludo_t] = pid

	var raw_host_tc: int = clampi(int(mabar_cfg.get("host_team", 0)), 0, team_color_to_ludo.size() - 1)
	if _host_peer > 0 and _peer_to_team.has(_host_peer):
		_host_team = int(_peer_to_team[_host_peer])
	else:
		_host_team = int(team_color_to_ludo[raw_host_tc])

	if _my_peer > 0 and _peer_to_team.has(_my_peer):
		_my_team = int(_peer_to_team[_my_peer])
	else:
		_my_team = _host_team

	var room_c: String = String(mabar_net.get("room_code"))
	_match_token = String(mabar_cfg.get("match_token", "")).strip_edges()
	_shared_token = _match_token != ""
	if live_peers is Array:
		for p in (live_peers as Array):
			if p is Dictionary:
				var peer: int = int(p.get("peerId", 0))
				var uid: String = String(p.get("uid", "")).strip_edges()
				if uid != "" and _peer_to_team.has(peer):
					_team_uid[int(_peer_to_team[peer])] = uid
	if _match_token == "":
		_match_token = "%s-%d" % [room_c if room_c != "" else "LUDO", Time.get_ticks_msec()]

	_net = LudoNetScript.new()
	_net.attach(_mabar)
	if not _net.skin_received.is_connected(_on_net_skin_received):
		_net.skin_received.connect(_on_net_skin_received)
	if not _net.emote_received.is_connected(_on_net_emote_received):
		_net.emote_received.connect(_on_net_emote_received)
	if not _net.gmode_received.is_connected(_on_net_gmode_received):
		_net.gmode_received.connect(_on_net_gmode_received)
	_net.set_assignment(_peer_to_team)

	if _mabar.has_signal("roster_updated") and not _mabar.roster_updated.is_connected(_on_roster_updated):
		_mabar.roster_updated.connect(_on_roster_updated)
	if _mabar.has_signal("status_changed") and not _mabar.status_changed.is_connected(_on_status_changed):
		_mabar.status_changed.connect(_on_status_changed)
	return true

func teardown() -> void:
	if _net != null:
		_net.detach()
		_net = null
	if _mabar != null and is_instance_valid(_mabar):
		if _mabar.has_signal("roster_updated") and _mabar.roster_updated.is_connected(_on_roster_updated):
			_mabar.roster_updated.disconnect(_on_roster_updated)
		if _mabar.has_signal("status_changed") and _mabar.status_changed.is_connected(_on_status_changed):
			_mabar.status_changed.disconnect(_on_status_changed)
	_mabar = null
	_online = false
	_is_host = false
	_my_peer = 0
	_host_peer = 0
	_host_team = 0
	_my_team = 0
	_match_token = ""
	_shared_token = false
	_team_uid.clear()
	_quit_teams.clear()
	_host_left = false
	_peer_to_team.clear()
	_team_to_peer.clear()
	_peer_names.clear()
	_ai_taken_over.clear()
	pending_roll_req = false
	pending_pick_req = false
	remote_end_placements.clear()

func drop_to_offline() -> void:
	if _net != null:
		_net.detach()
	_online = false
	_is_host = false
	pending_roll_req = false
	pending_pick_req = false

# ---------------------------------------------------------------- status & kepemilikan tim
func is_online() -> bool:
	return _online and _net != null and bool(_net.is_online())

func is_host() -> bool:
	return is_online() and _is_host

func is_guest() -> bool:
	return is_online() and not _is_host

# Hanya Host (atau mode offline) yang boleh menjalankan AI, mengocok angka dadu, & timeout auto-aksi
func can_run_authority() -> bool:
	return (not is_online()) or _is_host

func my_team() -> int:
	return _my_team

func host_team() -> int:
	return _host_team

func match_token() -> String:
	return _match_token

# Urutan giliran kanonik dihitung dari tim Host agar identik di semua klien (aturan 2 LUDO_MABAR_PLAN)
func canonical_active_teams(player_count: int) -> Array:
	if player_count <= 2:
		return [_host_team, (_host_team + 2) % 4]
	return [_host_team, (_host_team + 1) % 4, (_host_team + 2) % 4, (_host_team + 3) % 4]

func is_team_human(team_idx: int) -> bool:
	if not is_online():
		return team_idx == _my_team
	return _team_to_peer.has(team_idx) and not _ai_taken_over.has(team_idx)

func is_team_local_human(team_idx: int) -> bool:
	if not is_online():
		return false
	return team_idx == _my_team and is_team_human(team_idx)

func is_team_remote_human(team_idx: int) -> bool:
	if not is_online():
		return false
	return is_team_human(team_idx) and team_idx != _my_team

func team_owner_peer(team_idx: int) -> int:
	return int(_team_to_peer.get(team_idx, 0))

func team_owner_name(team_idx: int) -> String:
	var pid: int = team_owner_peer(team_idx)
	if pid > 0 and _peer_names.has(pid):
		var nm: String = String(_peer_names[pid]).strip_edges()
		if nm != "":
			return nm
	return ""

func mark_team_ai(team_idx: int) -> void:
	_ai_taken_over[team_idx] = true

func mark_team_quit(team_idx: int) -> void:
	_quit_teams[team_idx] = true

# Laporan hasil room untuk rank: urutan juara, pemain manusia saja, yang keluar paling bawah
func room_report(ordered_teams: Array, captures: Dictionary, deaths: Dictionary = {}) -> Dictionary:
	if not (is_online() or _host_left) or not _shared_token:
		return {}
	var stayed: Array = []
	var quit: Array = []
	for t_v in ordered_teams:
		var t: int = int(t_v)
		if not _team_uid.has(t):
			continue
		var gone: bool = _quit_teams.has(t)
		var row: Dictionary = {"player_id": _team_uid[t], "captures": int(captures.get(t, 0)), "deaths": int(deaths.get(t, 0)), "quit": gone}
		if gone:
			quit.append(row)
		else:
			stayed.append(row)
	if stayed.size() + quit.size() < 2:
		return {}
	return {"room_match_id": _match_token, "results": stayed + quit}

func make_match_id(player_id: String) -> String:
	var pid_s: String = player_id.strip_edges()
	if pid_s == "":
		pid_s = "local"
	return "%s:%s" % [_match_token if _match_token != "" else "LUDO", pid_s]

# ---------------------------------------------------------------- kirim paket (tervalidasi via LudoNet)
func clear_turn_pending() -> void:
	pending_roll_req = false
	pending_pick_req = false

func send_roll_req(team_idx: int) -> bool:
	if not is_guest() or pending_roll_req:
		return false
	var ok: bool = bool(_net.send_roll_req(team_idx))
	if ok:
		pending_roll_req = true
	return ok

func broadcast_roll(team_idx: int, val: int, idx: int = -1, proof: int = 0) -> bool:
	if not is_host():
		return false
	return bool(_net.send_roll(team_idx, val, idx, proof))

func send_pick_req(team_idx: int, pawn_idx: int) -> bool:
	if not is_guest() or pending_pick_req:
		return false
	var ok: bool = bool(_net.send_pick_req(team_idx, pawn_idx))
	if ok:
		pending_pick_req = true
	return ok

func broadcast_pick(team_idx: int, pawn_idx: int) -> bool:
	if not is_host():
		return false
	return bool(_net.send_pick(team_idx, pawn_idx))

func broadcast_ai(team_idx: int) -> bool:
	if not is_host():
		return false
	return bool(_net.send_ai(team_idx))

func broadcast_end(placements: Array) -> bool:
	if not is_host():
		return false
	return bool(_net.send_end(placements))

func broadcast_gmode(state: Dictionary) -> bool:
	if not is_host():
		return false
	return bool(_net.send_gmode(state))

func _on_net_gmode_received(state: Dictionary) -> void:
	if _is_host:
		return
	peer_gmode_received.emit(state)

# Ambil paket berikutnya yang cocok dengan fase lokal.
# Host mengabaikan pantulan paket HOST_ONLY miliknya sendiri agar tidak eksekusi ganda.
func pop_packet(phase: String) -> Dictionary:
	if not is_online():
		return {}
	for _guard in range(16):
		var pkt: Dictionary = _net.pop_for(phase)
		if pkt.is_empty():
			return {}
		var t: String = String(pkt.get("t", ""))
		if _is_host and LudoNetScript.HOST_ONLY.has(t):
			continue
		return pkt
	return {}

# ---------------------------------------------------------------- deteksi keluar / putus (LM6)
func _on_roster_updated(peers: Array, _specs: int) -> void:
	if not is_online():
		return
	var alive: Dictionary = {}
	for p in peers:
		if p is Dictionary:
			alive[int(p.get("peerId", 0))] = true

	# Host memantau tamu yang keluar -> tandai AI & siarkan ludo_ai
	if _is_host:
		for pid_k in _peer_to_team.keys():
			var pid: int = int(pid_k)
			if pid == _my_peer:
				continue
			var team_idx: int = int(_peer_to_team[pid_k])
			if not alive.has(pid) and not _ai_taken_over.has(team_idx):
				_ai_taken_over[team_idx] = true
				var pname: String = String(_peer_names.get(pid, "Pemain"))
				broadcast_ai(team_idx)
				peer_left_team.emit(team_idx, pname)
	else:
		# Bila Host sendiri keluar dari room, lanjutkan lokal dengan AI agar tamu tidak macet
		if _host_peer > 0 and not alive.has(_host_peer):
			_host_left = true
			_quit_teams[_host_team] = true
			drop_to_offline()
			connection_lost.emit()

func host_left() -> bool:
	return _host_left

func _on_status_changed(_txt: String, connected: bool) -> void:
	if _online and not connected:
		drop_to_offline()
		connection_lost.emit()

func _on_net_skin_received(team_idx: int, pawn_id: String, dice_id: String, flag_id: String = "") -> void:
	peer_skin_received.emit(team_idx, pawn_id, dice_id, flag_id)

func broadcast_my_skin(pawn_id: String, dice_id: String, flag_id: String = "") -> bool:
	if not is_online() or _my_team < 0:
		return false
	return bool(_net.send_skin(_my_team, pawn_id, dice_id, flag_id))

func _on_net_emote_received(team_idx: int, kind: String) -> void:
	peer_emote_received.emit(team_idx, kind)

func broadcast_my_emote(kind: String) -> bool:
	if not is_online() or _my_team < 0:
		return false
	return bool(_net.send_emote(_my_team, kind))
