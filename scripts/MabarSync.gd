extends Node
# MabarSync.gd — Modul sinkronisasi Online Mabar terisolasi untuk Main.gd (Host-Authoritative).
# Seluruh jalur OFFLINE tidak tersentuh: saat MabarNet.is_online() == false, modul ini pasif 100%.
# Menyinkronkan: 16 Unit + Respawn + Senjata + Tembakan + Base HP/Eliminasi + Stacking Pad + Kotak + NPC Netral.

var _main: Node = null
var _mabar_peers: Dictionary = {}   # peer_id -> Unit
var _peer_teams: Dictionary = {}    # peer_id -> team_id (0..3)
var _net_units: Dictionary = {}     # net_id (team*10+slot) -> Unit
var _my_nid: int = -1                # net id unit milik pemain lokal
var host_active_nid: int = 0         # net id unit yang sedang dikendalikan Host (untuk POV Host Spectator)
var _pending_nids: Dictionary = {}   # team -> Array net id unit yang menunggu respawn (urut FIFO, sama dengan antrean Main)
var _peer_nid: Dictionary = {}       # peer_id -> net id slot miliknya
var _peer_names: Dictionary = {}     # peer_id -> nama tampilan pemain
var _peer_last_rx_ms: Dictionary = {} # peer_id -> timestamp msec paket pose terakhir
var _peer_ai_fallback: Dictionary = {} # peer_id -> true bila AI sedang ambil alih sementara (sinyal putus)
var _peer_watch_acc: float = 0.0
var _peer_stats: Dictionary = {}     # peer_id -> {kills, deaths, assists, bases_destroyed, damage_dealt, team_id}
var _match_token: String = ""
var _recorded_mabar_matches: Dictionary = {}
var _crate_acc: float = 0.0
var _sync_acc: float = 0.0
var _world_acc: float = 0.0
const CrateScript: Script = preload("res://scripts/Crate.gd")
var _carry_mirrors: Dictionary = {}   # net id -> Crate tiruan (visual) yang sedang dibawa unit lain (sisi Tamu)

func setup(main_node: Node) -> void:
	_main = main_node
	if not MabarNet.packet_received.is_connected(_on_packet):
		MabarNet.packet_received.connect(_on_packet)
	if not MabarNet.roster_updated.is_connected(_on_roster_live):
		MabarNet.roster_updated.connect(_on_roster_live)

func reset() -> void:
	for cm in _carry_mirrors.values():
		if is_instance_valid(cm):
			(cm as Node3D).queue_free()
	_carry_mirrors.clear()
	_mabar_peers.clear()
	_peer_teams.clear()
	_net_units.clear()
	_my_nid = -1
	host_active_nid = 0
	_pending_nids.clear()
	_peer_nid.clear()
	_peer_names.clear()
	_peer_last_rx_ms.clear()
	_peer_ai_fallback.clear()
	_peer_watch_acc = 0.0
	_peer_stats.clear()
	_match_token = "%s-%d" % [MabarNet.room_code if MabarNet.room_code != "" else "ROOM", Time.get_ticks_msec()]
	_crate_acc = 0.0
	_sync_acc = 0.0
	_world_acc = 0.0

func is_active() -> bool:
	return _main != null and _main.match_started and MabarNet.is_online()

func is_guest() -> bool:
	return MabarNet.is_online() and (not MabarNet.is_host or MabarNet.is_spectator)

func _find_team_for_color(color_idx: int) -> int:
	if _main == null or not ("team_color_idx" in _main):
		return 0
	var tlist: Array = _main.team_color_idx
	for t in range(tlist.size()):
		if int(tlist[t]) == color_idx:
			return t
	return 0

func _is_enemy_mode() -> bool:
	return MabarNet.is_online() and MabarNet.mabar_role == "enemy"

func get_local_team() -> int:
	if not MabarNet.is_online() or MabarNet.is_spectator or MabarNet.is_host:
		return 0
	return 1 if _is_enemy_mode() else 0

func get_local_slot(squad_size: int, target_team: int = 0) -> int:
	if not MabarNet.is_online():
		return 0
	if MabarNet.is_spectator:
		return -1
	if MabarNet.is_host:
		return 0
	var idx_in_team: int = 1 if target_team == 0 else 0
	for p in MabarNet.peers:
		if p is Dictionary and not bool(p.get("spectator", false)):
			var pid: int = int(p.get("peerId", 0))
			if pid == MabarNet.peer_id:
				return clampi(idx_in_team, 0, squad_size - 1)
			if not bool(p.get("isHost", false)):
				var pcol: int = int(p.get("color", 0))
				var host_col: int = int(_main.player_color_idx) if (_main != null and "player_color_idx" in _main) else 0
				var peer_enemy: bool = (String(p.get("role", "")) == "enemy") or _is_enemy_mode()
				var is_rival: bool = peer_enemy and (pcol != host_col)
				if target_team == 0 and not is_rival:
					idx_in_team += 1
				elif target_team != 0 and is_rival:
					idx_in_team += 1
	return clampi(idx_in_team, 0, squad_size - 1)

# Mengembalikan dictionary key "team*10+slot" -> peer_id untuk peer manusia lain
func get_remote_slots(squad_size: int) -> Dictionary:
	var out: Dictionary = {}
	if not MabarNet.is_online():
		return out
	var coop_slot: int = 1
	var rival_slot: int = 0
	var host_col: int = int(_main.player_color_idx) if (_main != null and "player_color_idx" in _main) else 0
	for p in MabarNet.peers:
		if p is Dictionary and not bool(p.get("spectator", false)):
			var pid: int = int(p.get("peerId", 0))
			if pid > 0 and pid != MabarNet.peer_id and not bool(p.get("isHost", false)):
				var pcol: int = int(p.get("color", 0))
				var peer_enemy: bool = (String(p.get("role", "")) == "enemy") or _is_enemy_mode()
				var is_rival: bool = peer_enemy and (pcol != host_col)
				if is_rival and rival_slot < squad_size:
					out[10 + rival_slot] = pid
					_peer_teams[pid] = 1
					rival_slot += 1
				elif not is_rival and coop_slot < squad_size:
					out[coop_slot] = pid
					_peer_teams[pid] = 0
					coop_slot += 1
	return out

func register_unit(u: Node3D, team_id: int, slot: int, is_local_player: bool, remote_slots: Dictionary) -> void:
	var nid: int = team_id * 10 + slot
	u.net_id = nid
	_net_units[nid] = u
	if not MabarNet.is_online():
		return
	if is_local_player:
		_my_nid = nid
		if MabarNet.peer_id > 0:
			_peer_teams[MabarNet.peer_id] = team_id
			_ensure_peer_stat(MabarNet.peer_id, team_id)
		return
	if remote_slots.has(nid):
		var rpid: int = int(remote_slots[nid])
		_peer_nid[rpid] = nid
		u.is_remote_player = true
		u.remote_peer_id = rpid
		_mabar_peers[rpid] = u
	elif is_guest():
		u.is_remote_player = true

# Main memanggil ini persis saat unit mati masuk antrean respawn (Host) — agar unit pengganti memakai net id yang SAMA
func queue_respawn_nid(team_id: int, nid: int) -> void:
	if not MabarNet.is_online() or not MabarNet.is_host:
		return
	if not _pending_nids.has(team_id):
		_pending_nids[team_id] = []
	(_pending_nids[team_id] as Array).append(nid)

# Host: unit tambahan (mis. engineer/medic dari pad) diberi net id slot kosong agar muncul di semua pemain
func register_extra_unit(team_id: int, u: Node3D) -> void:
	if not MabarNet.is_online() or not MabarNet.is_host:
		return
	var reserved: Array = _pending_nids.get(team_id, [])
	for slot in range(4):
		var nid: int = team_id * 10 + slot
		if reserved.has(nid):
			continue
		var prev = _net_units.get(nid, null)
		if prev == null or not is_instance_valid(prev) or prev.is_dead:
			u.net_id = nid
			_net_units[nid] = u
			return

func set_host_active_nid(nid: int) -> void:
	if MabarNet.is_online() and MabarNet.is_host:
		_my_nid = nid
		host_active_nid = nid

func get_host_active_unit() -> Node3D:
	var u = _net_units.get(host_active_nid, null)
	if u != null and is_instance_valid(u) and not u.is_dead and u.visible:
		return u
	var fb = _net_units.get(0, null)
	if fb != null and is_instance_valid(fb) and not fb.is_dead and fb.visible:
		return fb
	return null

func get_unit_owner_info(u: Node3D) -> Dictionary:
	if not MabarNet.is_online() or u == null or not is_instance_valid(u):
		return {"is_human": false, "kind": "BOT", "name": "", "priority": 2}
	var nid: int = int(u.net_id)
	if nid == host_active_nid:
		var hname: String = ""
		for p in MabarNet.peers:
			if p is Dictionary and bool(p.get("isHost", false)):
				hname = String(p.get("name", "")).strip_edges().substr(0, 12)
				break
		return {"is_human": true, "kind": "HOST", "name": hname, "priority": 0}
	var pid: int = int(u.remote_peer_id)
	if pid <= 0:
		for k in _peer_nid.keys():
			if int(_peer_nid[k]) == nid:
				pid = int(k)
				break
	if pid > 0:
		var gname: String = ""
		for p in MabarNet.peers:
			if p is Dictionary and not bool(p.get("spectator", false)) and int(p.get("peerId", 0)) == pid:
				gname = String(p.get("name", "")).strip_edges().substr(0, 12)
				break
		return {"is_human": true, "kind": "GUEST", "name": gname, "priority": 1}
	return {"is_human": false, "kind": "BOT", "name": "", "priority": 2}

func on_unit_died(_unit: Node3D) -> void:
	# Pure Host-Authoritative: Guest tidak lagi melaporkan kematian sendiri ke Host;
	# hidup/mati semua unit 100% ditentukan oleh snapshot "world" dari Host.
	return

# Host: unit pengganti mewarisi net id & kepemilikan peer dari unit yang mati. Return true bila itu slot milik Host sendiri.
func on_unit_respawned(team_id: int, nu: Node3D, squad_size: int) -> bool:
	if not MabarNet.is_online():
		return false
	var nid: int = -1
	var lst: Array = _pending_nids.get(team_id, [])
	while not lst.is_empty() and nid < 0:
		nid = int(lst.pop_front())
	if nid < 0:
		# cadangan: slot tim yang unitnya sudah tidak valid/mati
		for slot in range(squad_size):
			var cand: int = team_id * 10 + slot
			var prev = _net_units.get(cand, null)
			if prev == null or not is_instance_valid(prev) or prev.is_dead:
				nid = cand
				break
	if nid < 0:
		return false
	nu.net_id = nid
	_net_units[nid] = nu
	for pid in _peer_nid.keys():
		if int(_peer_nid[pid]) == nid:
			nu.is_remote_player = true
			nu.remote_peer_id = int(pid)
			_mabar_peers[pid] = nu
			_peer_teams[pid] = team_id
	return nid == _my_nid

func on_local_action(act: String) -> void:
	if not is_active() or MabarNet.is_spectator:
		return
	var ap: Node3D = _main.get_active_player()
	var nid: int = ap.net_id if (ap != null and is_instance_valid(ap)) else -1
	if act == "fire":
		if is_guest():
			var d: Vector3 = ap.get_facing_dir() if (ap != null and is_instance_valid(ap) and ap.has_method("get_facing_dir")) else Vector3.FORWARD
			MabarNet.send_packet({"t": "ufire", "nid": nid, "dx": snappedf(d.x, 0.02), "dz": snappedf(d.z, 0.02)})
	else:
		MabarNet.send_packet({"t": "act", "a": act, "nid": nid})

func notify_unit_fire(unit: Node3D, dir: Vector3) -> void:
	if not is_active() or not MabarNet.is_host or unit == null or not is_instance_valid(unit):
		return
	var nid: int = int(unit.net_id)
	if nid < 0:
		return
	MabarNet.send_packet({"t": "ufire", "nid": nid, "dx": snappedf(dir.x, 0.02), "dz": snappedf(dir.z, 0.02)})

func notify_crate_spawned(pos_xz: Vector2, ctype: String, cid: int = -1, wkind: String = "") -> void:
	if is_active() and MabarNet.is_host:
		MabarNet.send_packet({"t": "crate", "x": snappedf(pos_xz.x, 0.1), "z": snappedf(pos_xz.y, 0.1), "c": ctype, "id": cid, "k": wkind})

func _collect_pads_snapshot() -> Array:
	var out: Array = []
	if _main == null or not ("_pads" in _main):
		return out
	var pads: Array = _main._pads
	for t in range(pads.size()):
		var p: Node3D = pads[t]
		if p == null or not is_instance_valid(p):
			out.append([t, 0, 0, 0, 0.0, 5.0, ""])
		else:
			var gold_n: int = 0
			for pc in p.crates:
				if is_instance_valid(pc) and pc.get("is_golden") == true:
					gold_n += 1
			out.append([
				t,
				p.crates.size(),
				1 if p.is_building else 0,
				p.build_power,
				snappedf(p.build_left, 0.1),
				snappedf(p.build_total, 0.1),
				String(p.ready_item),
				snappedf(p.global_position.x, 0.1),
				snappedf(p.global_position.z, 0.1),
				gold_n,
			])
	return out

# Jenis peti yang sedang dibawa unit ("" bila tidak membawa) — dikirim Host agar Tamu melihat peti di atas kepala unit lain
func _carry_kind(u: Node3D) -> String:
	var c: Variant = u.get("carried_crate")
	if c is Node3D and is_instance_valid(c):
		return String(c.get("crate_type"))
	return ""

# Tamu: tampilkan / hapus peti tiruan (visual saja, tidak ikut grup "crates") di atas unit lain
func _sync_carry_mirror(nid: int, u: Node3D, kind: String) -> void:
	var cur: Variant = _carry_mirrors.get(nid, null)
	if cur != null and not is_instance_valid(cur):
		_carry_mirrors.erase(nid)
		cur = null
	if kind == "" or u == null or not is_instance_valid(u):
		if cur != null:
			(cur as Node3D).queue_free()
			_carry_mirrors.erase(nid)
		return
	if cur != null and String(cur.get("crate_type")) != kind:
		(cur as Node3D).queue_free()
		_carry_mirrors.erase(nid)
		cur = null
	if cur == null:
		var c := Node3D.new()
		c.set_script(CrateScript)
		c.crate_type = kind
		c.is_golden = (kind == "golden")
		c.is_carried = true
		c.is_falling = false
		c.net_cid = -1
		u.get_parent().add_child(c)
		c.remove_from_group("crates")
		_carry_mirrors[nid] = c

func _update_carry_mirrors() -> void:
	for nid in _carry_mirrors.keys():
		var c: Variant = _carry_mirrors[nid]
		var u: Variant = _net_units.get(nid, null)
		if not is_instance_valid(c):
			_carry_mirrors.erase(nid)
			continue
		if u == null or not is_instance_valid(u) or u.is_dead:
			(c as Node3D).queue_free()
			_carry_mirrors.erase(nid)
			continue
		(c as Node3D).global_position = (u as Node3D).global_position + Vector3(0, 2.95, 0)
		(c as Node3D).rotation.y = (u as Node3D).get_facing_yaw()

func tick(delta: float) -> void:
	if is_guest():
		_update_carry_mirrors()
	if not is_active():
		return
	var ap: Node3D = _main.get_active_player()
	# Tamu hanya mengirim pose (posisi & arah) — Host tetap otoritas tunggal untuk HP, senjata, amunisi, shield, & tank
	if is_guest() and not MabarNet.is_spectator and ap != null and is_instance_valid(ap) and not ap.is_dead:
		_sync_acc += delta
		if _sync_acc >= 0.05:
			_sync_acc = 0.0
			MabarNet.send_packet({
				"t": "state",
				"nid": ap.net_id,
				"x": snappedf(ap.global_position.x, 0.05),
				"y": snappedf(ap.global_position.y, 0.05),
				"z": snappedf(ap.global_position.z, 0.05),
				"r": snappedf(ap.get_facing_yaw(), 0.05),
			})

	# Host: pantau koneksi Tamu — bila diam/putus >8 dtk tanpa paket pose, serahkan sementara ke AI
	if MabarNet.is_host:
		_peer_watch_acc += delta
		if _peer_watch_acc >= 1.0:
			_peer_watch_acc = 0.0
			var now_ms: int = Time.get_ticks_msec()
			for pid in _mabar_peers.keys():
				if _peer_last_rx_ms.has(pid) and not _peer_ai_fallback.has(pid):
					if now_ms - int(_peer_last_rx_ms[pid]) > 8000:
						_peer_ai_fallback[pid] = true
						var su = _mabar_peers[pid]
						if su != null and is_instance_valid(su):
							su.is_remote_player = false
							su.is_player_controlled = false
						if _main != null and _main.has_method("show_banner"):
							_main.show_banner("⚠️ %s sinyal putus · AI ambil alih sementara" % String(_peer_names.get(pid, "Pemain")))

	# Host: daftar peti lepas ~2 Hz agar jumlah & posisi peti 1:1 di semua pemain
	if MabarNet.is_host:
		_crate_acc += delta
		if _crate_acc >= 0.5:
			_crate_acc = 0.0
			MabarNet.send_packet({"t": "crates", "c": _main.get_loose_crates_snapshot()})

	# Host mengirim snapshot dunia tunggal (~16.6 Hz): 16 unit + senjata + shield + tank + 4 Base HP + team_alive + Pads + NPC Netral
	if MabarNet.is_host:
		_world_acc += delta
		if _world_acc >= 0.06:
			_world_acc = 0.0
			var u_arr: Array = []
			for nid in _net_units.keys():
				var u = _net_units[nid]
				if u == null or not is_instance_valid(u) or u.is_dead:
					u_arr.append([int(nid), 0.0, 0.0, 0.0, 0, 0, ""])   # mati / menunggu respawn
					continue
				var p: Vector3 = u.global_position
				var xp_total: int = int(u.unit_xp) + (int(_main.player_xp) if u == _main.get_active_player() else 0)
				u_arr.append([
					int(nid),
					snappedf(p.x, 0.1),
					snappedf(p.z, 0.1),
					snappedf(u.get_facing_yaw(), 0.1),
					int(u.hp),
					1,
					String(u.weapon),
					xp_total,
					String(u.role),
					_carry_kind(u),
					int(u.ammo),
					int(roundf(u.shield_hp)),
					1 if u.is_tank else 0,
				])
			var b_arr: Array = [int(_main.base_hp[0]), int(_main.base_hp[1]), int(_main.base_hp[2]), int(_main.base_hp[3])]
			var ta_arr: Array = [
				1 if bool(_main.team_alive[0]) else 0,
				1 if bool(_main.team_alive[1]) else 0,
				1 if bool(_main.team_alive[2]) else 0,
				1 if bool(_main.team_alive[3]) else 0,
			]
			var n_arr: Array = []
			var npcs: Array = _main.get_tree().get_nodes_in_group("neutral_npcs")
			for i in range(npcs.size()):
				var npc: Node3D = npcs[i]
				if is_instance_valid(npc):
					n_arr.append([i, snappedf(npc.global_position.x, 0.1), snappedf(npc.global_position.z, 0.1), snappedf(npc.rotation.y, 0.1)])
			var rq_arr: Array = []
			for rt in range(4):
				rq_arr.append([(_main._respawn_queues[rt] as Array).size(), snappedf(float(_main._respawn_timers[rt]), 0.1)])
			MabarNet.send_packet({"t": "world", "u": u_arr, "b": b_arr, "ta": ta_arr, "n": n_arr, "p": _collect_pads_snapshot(), "c": _main._unit_counts(), "rq": rq_arr, "rd": _main._respawn_delay(), "hn": _my_nid})

# Tamu: buat unit sesuai net id dari snapshot Host (boneka rekan/AI yang hilang, atau unit milikku setelah respawn)
func _guest_spawn_unit(nid: int, x: float, z: float, is_mine: bool, role: String = "") -> void:
	var team_id: int = nid / 10
	var slot: int = nid % 10
	if team_id < 0 or team_id > 3 or slot > 3:
		return
	var nu: Node3D = _main.spawn_net_unit(team_id, slot, Vector3(x, _main.get_ground_height(x, z), z), is_mine, role)
	nu.net_id = nid
	_net_units[nid] = nu
	if is_mine:
		nu.is_remote_player = false
	else:
		nu.is_remote_player = true

func _on_roster_live(peers_arr: Array, _specs: int) -> void:
	if not is_active():
		return
	var active_pids: Dictionary = {}
	for p0 in peers_arr:
		if p0 is Dictionary and not bool(p0.get("spectator", false)):
			var pid0: int = int(p0.get("peerId", 0))
			if pid0 > 0:
				active_pids[pid0] = true
				_peer_names[pid0] = String(p0.get("name", "Pemain"))

	# Deteksi Tamu yang keluar/terputus -> langsung kembalikan unitnya ke mode AI agar tidak diam membeku!
	for old_pid in _mabar_peers.keys().duplicate():
		if not active_pids.has(old_pid):
			var old_u = _mabar_peers[old_pid]
			if old_u != null and is_instance_valid(old_u):
				old_u.is_remote_player = false
				old_u.remote_peer_id = 0
				old_u.is_player_controlled = false
			_mabar_peers.erase(old_pid)
			_peer_nid.erase(old_pid)
			_peer_last_rx_ms.erase(old_pid)
			_peer_ai_fallback.erase(old_pid)
			if _main != null and _main.has_method("show_banner"):
				_main.show_banner("⚠️ %s keluar · Diambil alih AI" % String(_peer_names.get(old_pid, "Pemain")))

	var coop_slot: int = 1
	var rival_slot: int = 0
	var host_col: int = int(_main.player_color_idx) if (_main != null and "player_color_idx" in _main) else 0
	for p in peers_arr:
		if p is Dictionary and not bool(p.get("spectator", false)):
			var pid: int = int(p.get("peerId", 0))
			if pid > 0 and pid != MabarNet.peer_id and not bool(p.get("isHost", false)):
				var pcol: int = int(p.get("color", 0))
				var is_rival: bool = (_is_enemy_mode() and pcol != host_col)
				var nid: int = -1
				var t_assign: int = 0
				if is_rival and rival_slot < 4:
					nid = 10 + rival_slot
					t_assign = 1
					rival_slot += 1
				elif not is_rival and coop_slot < 4:
					nid = coop_slot
					t_assign = 0
					coop_slot += 1
				if nid >= 0 and _net_units.has(nid):
					var u = _net_units[nid]
					if u != null and is_instance_valid(u):
						var is_new: bool = not _mabar_peers.has(pid)
						u.is_remote_player = true
						u.remote_peer_id = pid
						_mabar_peers[pid] = u
						_peer_teams[pid] = t_assign
						_peer_nid[pid] = nid
						if is_new:
							_peer_last_rx_ms[pid] = Time.get_ticks_msec()
							_peer_ai_fallback.erase(pid)


func _ensure_peer_stat(pid: int, team_id: int = 0) -> Dictionary:
	if not _peer_stats.has(pid):
		_peer_stats[pid] = {
			"kills": 0,
			"deaths": 0,
			"assists": 0,
			"bases_destroyed": 0,
			"damage_dealt": 0.0,
			"team_id": team_id,
		}
	return _peer_stats[pid]

func _unit_peer_id(u: Node3D) -> int:
	if u == null or not is_instance_valid(u):
		return 0
	if int(u.remote_peer_id) > 0:
		return int(u.remote_peer_id)
	if MabarNet.is_host and MabarNet.peer_id > 0 and (int(u.net_id) == _my_nid or bool(u.is_player_controlled)):
		return MabarNet.peer_id
	return 0

func record_host_kill(attacker_unit: Node3D, victim_unit: Node3D) -> void:
	if not is_active() or not MabarNet.is_host:
		return
	var apid: int = _unit_peer_id(attacker_unit)
	if apid > 0:
		var st: Dictionary = _ensure_peer_stat(apid, int(attacker_unit.team))
		st["kills"] = int(st.get("kills", 0)) + 1
	var vpid: int = _unit_peer_id(victim_unit)
	if vpid > 0:
		var vst: Dictionary = _ensure_peer_stat(vpid, int(victim_unit.team))
		vst["deaths"] = int(vst.get("deaths", 0)) + 1

func record_host_base_destroyed(team_id: int) -> void:
	if not is_active() or not MabarNet.is_host:
		return
	for pid_k in _peer_teams.keys():
		var pid: int = int(pid_k)
		if int(_peer_teams[pid_k]) == team_id:
			var st: Dictionary = _ensure_peer_stat(pid, team_id)
			st["bases_destroyed"] = int(st.get("bases_destroyed", 0)) + 1

func broadcast_host_match_result(winning_team: int, duration_s: int, difficulty: String, map_id: String, mode_id: String) -> Dictionary:
	if not MabarNet.is_online() or not MabarNet.is_host or MabarNet.is_spectator:
		return {}
	var per_peer: Dictionary = {}
	var best_score: float = -999999.0
	var mvp_pid: int = -1
	for p in MabarNet.peers:
		if not (p is Dictionary) or bool(p.get("spectator", false)):
			continue
		var pid: int = int(p.get("peerId", 0))
		if pid <= 0:
			continue
		var pteam: int = int(_peer_teams.get(pid, 1 if (int(p.get("isHost", false)) == 0 and MabarNet.mabar_role == "enemy") else 0))
		var raw_s: Dictionary = _ensure_peer_stat(pid, pteam)
		var k_n: int = int(raw_s.get("kills", 0))
		var a_n: int = int(raw_s.get("assists", 0))
		var b_n: int = int(raw_s.get("bases_destroyed", 0))
		var d_n: int = int(raw_s.get("deaths", 0))
		var dmg_f: float = float(raw_s.get("damage_dealt", 0.0))
		var score: float = float(k_n) * 3.0 + float(a_n) * 1.0 + float(b_n) * 10.0 + (dmg_f / 100.0) - float(d_n) * 1.0
		var won_p: bool = (pteam == winning_team)
		per_peer[str(pid)] = {
			"peer_id": pid,
			"team_id": pteam,
			"won": won_p,
			"kills": k_n,
			"deaths": d_n,
			"assists": a_n,
			"bases_destroyed": b_n,
			"mvp_score": score,
			"mvp": false,
		}
		if won_p and score > best_score:
			best_score = score
			mvp_pid = pid
	if mvp_pid > 0 and per_peer.has(str(mvp_pid)):
		(per_peer[str(mvp_pid)] as Dictionary)["mvp"] = true

	var pkt: Dictionary = {
		"t": "match_result",
		"match_id": _match_token if _match_token != "" else "MABAR-%d" % Time.get_ticks_msec(),
		"winning_team": winning_team,
		"duration_s": duration_s,
		"difficulty": difficulty,
		"map_id": map_id,
		"mode": mode_id,
		"peers": per_peer,
	}
	MabarNet.send_packet(pkt)
	return per_peer.get(str(MabarNet.peer_id), {})

func apply_mabar_match_result(pkt: Dictionary) -> void:
	if MabarNet.is_spectator or _main == null:
		return
	var mid: String = String(pkt.get("match_id", ""))
	if mid == "" or _recorded_mabar_matches.has(mid):
		return
	_recorded_mabar_matches[mid] = true
	var peers_map: Variant = pkt.get("peers", {})
	if not (peers_map is Dictionary):
		return
	var my_key: String = str(MabarNet.peer_id)
	if not (peers_map as Dictionary).has(my_key):
		return
	var mine: Dictionary = (peers_map as Dictionary)[my_key] as Dictionary
	if _main.has_method("apply_authoritative_mabar_result"):
		_main.apply_authoritative_mabar_result(mine, pkt)

func _on_packet(pkt: Dictionary) -> void:
	if not is_active():
		return
	var t: String = String(pkt.get("t", ""))

	if t == "match_result" and is_guest():
		apply_mabar_match_result(pkt)
		return

	# 1. Snapshot dunia tunggal dari Host (hanya diterapkan oleh Tamu & Spectator)
	if t == "world" and is_guest():
		if pkt.has("hn"):
			host_active_nid = int(pkt["hn"])
		var ulist: Variant = pkt.get("u", [])
		if ulist is Array:
			for item in ulist:
				if item is Array and item.size() >= 6:
					var nid: int = int(item[0])
					var alive: bool = int(item[5]) == 1
					var u = _net_units.get(nid, null)
					var valid: bool = u != null and is_instance_valid(u) and not u.is_dead
					var ux: float = float(item[1])
					var uz: float = float(item[2])
					if alive and item.size() >= 8:
						var xp_v: int = int(item[7])
						if nid == _my_nid:
							_main.player_xp = xp_v
							if valid:
								u.unit_xp = 0
						elif valid:
							u.unit_xp = xp_v
					var role_str: String = String(item[8]) if item.size() >= 9 else ""
					var w_str: String = String(item[6]) if item.size() >= 7 else ""
					var ammo_v: int = int(item[10]) if item.size() >= 11 else 0
					var sh_v: float = float(item[11]) if item.size() >= 12 else -1.0
					var tk_i: int = int(item[12]) if item.size() >= 13 else -1
					if nid == _my_nid:
						# Unit milikku: Host otoritas tunggal untuk hidup/mati, HP, senjata, amunisi, shield, & tank.
						if not alive:
							if valid:
								u.force_net_death()
						else:
							if not valid:
								_guest_spawn_unit(nid, ux, uz, true, role_str)
								u = _net_units.get(nid, null)
							if u != null and is_instance_valid(u) and not u.is_dead:
								u.apply_authoritative_local_state(
									float(item[4]),
									w_str,
									ammo_v,
									sh_v if sh_v >= 0.0 else 0.0,
									tk_i == 1
								)
								if Vector2(u.global_position.x - ux, u.global_position.z - uz).length() > 6.5:
									var tgt_me: Vector3 = Vector3(ux, _main.get_ground_height(ux, uz), uz)
									u.global_position = u.global_position.lerp(tgt_me, 0.45)
						continue
					if not valid:
						if alive:
							_guest_spawn_unit(nid, ux, uz, false, role_str)
						continue
					if not alive:
						# mati menurut Host: sembunyikan di posisi terakhir (jangan teleport ke 0,0)
						u.apply_remote_state(u.global_position, u.get_facing_yaw(), 1.0, false, "")
						_sync_carry_mirror(nid, u, "")
						continue
					if role_str != "" and u.role != role_str:
						u.queue_free()
						_net_units.erase(nid)
						_guest_spawn_unit(nid, ux, uz, false, role_str)
						u = _net_units.get(nid, null)
						if u == null or not is_instance_valid(u):
							continue
					var tgt: Vector3 = Vector3(ux, _main.get_ground_height(ux, uz), uz)
					if not u.visible:
						u.global_position = tgt   # baru respawn: langsung pindah, jangan meluncur dari tempat matinya
					u.apply_remote_state(tgt, float(item[3]), float(item[4]), true, w_str, sh_v, tk_i)
					_sync_carry_mirror(nid, u, String(item[9]) if item.size() >= 10 else "")
					if item.size() >= 11 and w_str != "" and w_str != "none":
						u.ammo = ammo_v
		var blist: Variant = pkt.get("b", [])
		if blist is Array and blist.size() >= 4:
			for i in range(4):
				var new_hp: float = float(blist[i])
				_main.base_hp[i] = new_hp
				if new_hp <= 0.0 and bool(_main.team_alive[i]) and _main.has_method("sync_remote_base_destroyed"):
					_main.sync_remote_base_destroyed(i)
		var talist: Variant = pkt.get("ta", [])
		if talist is Array and talist.size() >= 4:
			for i in range(4):
				if int(talist[i]) == 0 and bool(_main.team_alive[i]) and _main.has_method("sync_remote_base_destroyed"):
					_main.sync_remote_base_destroyed(i)
		var clist2: Variant = pkt.get("c", [])
		if clist2 is Array and (clist2 as Array).size() == 4:
			_main.net_counts = clist2
		var rqlist: Variant = pkt.get("rq", [])
		if rqlist is Array and (rqlist as Array).size() == 4:
			_main.net_rq = rqlist
		_main.net_respawn_delay = float(pkt.get("rd", 10.0))
		var plist: Variant = pkt.get("p", [])
		if plist is Array and ("_pads" in _main):
			for pitem in plist:
				if pitem is Array and pitem.size() >= 7:
					var ti: int = int(pitem[0])
					if ti >= 0 and ti < _main._pads.size():
						var pad_n: Node3D = _main._pads[ti]
						if pad_n != null and is_instance_valid(pad_n) and pad_n.has_method("apply_net_state"):
							pad_n.net_slave = true
							if pitem.size() >= 9:
								var px: float = float(pitem[7])
								var pz: float = float(pitem[8])
								if absf(pad_n.global_position.x - px) > 0.3 or absf(pad_n.global_position.z - pz) > 0.3:
									pad_n.global_position = Vector3(px, _main.get_ground_height(px, pz), pz)
							var g_cnt: int = int(pitem[9]) if pitem.size() >= 10 else 0
							pad_n.apply_net_state(int(pitem[1]), int(pitem[2]) == 1, int(pitem[3]), float(pitem[4]), float(pitem[5]), String(pitem[6]), g_cnt)
		var nlist: Variant = pkt.get("n", [])
		if nlist is Array:
			var npcs: Array = _main.get_tree().get_nodes_in_group("neutral_npcs")
			for nitem in nlist:
				if nitem is Array and nitem.size() >= 4:
					var ni: int = int(nitem[0])
					if ni >= 0 and ni < npcs.size() and is_instance_valid(npcs[ni]):
						var nx: float = float(nitem[1])
						var nz: float = float(nitem[2])
						var npc: Node3D = npcs[ni]
						npc.global_position = npc.global_position.lerp(Vector3(nx, _main.get_ground_height(nx, nz), nz), 0.35)
						npc.rotation.y = lerp_angle(npc.rotation.y, float(nitem[3]), 0.35)
		return

	# 2. Event kotak jatuh / airdrop dari Host -> Tamu langsung jatuhkan di koordinat identik
	if t == "crate" and is_guest():
		_main.spawn_synced_crate(Vector2(float(pkt.get("x", 0.0)), float(pkt.get("z", 0.0))), String(pkt.get("c", "normal")), int(pkt.get("id", -1)), false, String(pkt.get("k", "")))
		return
	if t == "crates" and is_guest():
		var clist: Variant = pkt.get("c", [])
		if clist is Array:
			_main.reconcile_crates(clist)
		return

	# 3. Event tembakan unit (manusia maupun AI) beserta arah tembak presisi
	if t == "ufire":
		var nid: int = int(pkt.get("nid", -1))
		var target_u = _net_units.get(nid, null)
		if target_u != null and is_instance_valid(target_u) and not target_u.is_dead:
			if pkt.has("dx") and pkt.has("dz") and target_u.has_method("set_facing_dir"):
				target_u.set_facing_dir(Vector3(float(pkt["dx"]), 0.0, float(pkt["dz"])))
			target_u.action_fire(true)
		return

	# 4. State / Aksi spesifik dari peer manusia lain (hanya Host yang memproses pose/aksi Tamu)
	if not MabarNet.is_host:
		return
	var from_id: int = int(pkt.get("from", 0))
	if from_id <= 0 or not _mabar_peers.has(from_id):
		return
	var ru = _mabar_peers[from_id]
	if pkt.has("nid"):
		var by_nid = _net_units.get(int(pkt.get("nid", -1)), null)
		if by_nid != null and is_instance_valid(by_nid) and not by_nid.is_dead and int(by_nid.remote_peer_id) == from_id:
			ru = by_nid
	if ru == null or not is_instance_valid(ru) or ru.is_dead:
		return
	if t == "state":
		_peer_last_rx_ms[from_id] = Time.get_ticks_msec()
		if _peer_ai_fallback.has(from_id):
			_peer_ai_fallback.erase(from_id)
			ru.is_remote_player = true
			if _main != null and _main.has_method("show_banner"):
				_main.show_banner("🟢 %s terhubung kembali" % String(_peer_names.get(from_id, "Pemain")))
		ru.apply_remote_pose(
			Vector3(float(pkt.get("x", 0.0)), float(pkt.get("y", 0.0)), float(pkt.get("z", 0.0))),
			float(pkt.get("r", 0.0))
		)
	elif t == "act":
		var a: String = String(pkt.get("a", ""))
		if a == "crate":
			ru.action_crate()
		elif a == "build":
			ru.action_build()
