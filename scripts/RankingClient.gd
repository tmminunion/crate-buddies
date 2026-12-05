extends Node

signal sync_completed(ok: bool, info: Dictionary)
signal leaderboard_loaded(ok: bool, data: Dictionary)
signal missions_loaded(ok: bool, missions: Array, day_key: String)
signal mission_claimed(ok: bool, mission_id: String, reward_xp: int, reward_rp: int)
signal shop_loaded(ok: bool, data: Dictionary)
signal item_purchased(ok: bool, item_id: String, message: String)
signal cosmetics_changed(loadout: Dictionary)
signal profile_synced(ok: bool, player: Dictionary)
signal profile_bootstrapped(ok: bool, player: Dictionary)
signal matchmaking_ready(ok: bool, opponents: Array)

const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const AiAccountsCatalog = preload("res://scripts/AiAccountsCatalog.gd")
const RacingCatalog = preload("res://modes/racing/RacingCatalog.gd")
const BallCatalog = preload("res://modes/cupball/BallCatalog.gd")
const SAVE_PATH: String = "user://ranking_state.json"

var base_url: String = "https://thecuptip.nufat.id"
var player_id: String = ""
var nickname: String = "Cup Buddy"
var avatar_color: int = 0
var avatar_id: String = "av_01"
var frame_id: String = "cyan"

var local_xp: int = 0
var local_wins: int = 0
var local_matches: int = 0
var total_kills: int = 0      # akumulasi seumur hidup (untuk K/D di profil)
var total_deaths: int = 0
var rank_points: int = 100
var tier: String = "Rookie C"
var active_season: String = "S1-2026"
var season_ends_at: String = "2027-01-01T00:00:00Z"
var vp_total: int = 0        # Victory Point musim ini (server yang menentukan; lokal = perkiraan)
var streak: int = 0          # menang beruntun
var best_streak: int = 0
const VP_MODE_BASE: Dictionary = {
	"tdm": 20, "br": 30, "racing": 15, "survival": 20, "bomb": 20,
	"flags": 20, "kill": 20, "koth": 20, "zombie": 20,
	"bossraid": 25, "tank": 20, "cupball": 20, "ludo": 20, "ranked": 25, "tournament": 30,
}
const AI_ID_PREFIX: String = "ai-bot-"

var pending_queue: Array = []
var match_history_local: Array = []
var rivals_local: Dictionary = {}
var daily_missions: Array = []
var day_key_wib: String = ""
var cached_leaderboard: Array = []
var ai_accounts: Array = []
var owned_cosmetics: Array = ["finish_copper", "hat_none", "trail_none", "celeb_classic"]
var equipped_cosmetics: Dictionary = {
	"finish": "finish_copper",
	"hat": "hat_none",
	"trail": "trail_none",
	"celeb": "celeb_classic",
}
var shop_catalog: Array = []

var active_season_title: String = ""
var last_server_sync_unix: int = 0
var _startup_sync_active: bool = false
var _sync_lb_done: bool = false
var _sync_missions_done: bool = false
var _sync_shop_done: bool = false
var _sync_lb_ok: bool = false
var _sync_missions_ok: bool = false
var _sync_shop_ok: bool = false

var _http_sync: HTTPRequest = null
var _http_lb: HTTPRequest = null
var _http_missions: HTTPRequest = null
var _http_claim: HTTPRequest = null
var _http_shop: HTTPRequest = null
var _http_shop_act: HTTPRequest = null
var _http_profile: HTTPRequest = null
var _http_bootstrap: HTTPRequest = null
var _http_mm: HTTPRequest = null
var _prefetched_match_ai: Array = []
var _prev_leaderboard_ranks: Dictionary = {}
var _pending_shop_action: Dictionary = {}
var _pending_claim_id: String = ""
var _bootstrap_is_reroll: bool = false
var _is_flushing: bool = false

func _ready() -> void:
	PlayerProfile.ensure_initialized()
	_load_local()
	_ensure_player_id()
	_ensure_ai_accounts()
	nickname = PlayerProfile.player_name()
	avatar_id = PlayerProfile.avatar_id()
	frame_id = PlayerProfile.frame_id()
	_ensure_http_nodes()
	if PlayerProfile.needs_server_bootstrap():
		bootstrap_profile(false)
	if not pending_queue.is_empty():
		flush_queue()

func begin_startup_sync() -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	_startup_sync_active = true
	_sync_lb_done = false
	_sync_missions_done = false
	_sync_shop_done = false
	_sync_lb_ok = false
	_sync_missions_ok = false
	_sync_shop_ok = false
	if not pending_queue.is_empty():
		flush_queue()
	fetch_leaderboard(100)
	fetch_missions()
	fetch_shop()
	request_matchmaking_ai(3)

func is_startup_sync_done() -> bool:
	if not _startup_sync_active:
		return true
	return _sync_lb_done and _sync_missions_done and _sync_shop_done

func is_data_fresh(max_age_sec: int = 45) -> bool:
	if last_server_sync_unix <= 0:
		return false
	var age: int = int(Time.get_unix_time_from_system()) - last_server_sync_unix
	return age >= 0 and age <= max_age_sec

func get_startup_sync_counts() -> Vector2i:
	var done: int = (1 if _sync_lb_done else 0) + (1 if _sync_missions_done else 0) + (1 if _sync_shop_done else 0)
	return Vector2i(done, 3)

func get_startup_sync_status_text() -> String:
	if not _sync_lb_done:
		return "Sinkronisasi leaderboard & ranking..."
	if not _sync_missions_done:
		return "Sinkronisasi battle pass & misi..."
	if not _sync_shop_done:
		return "Sinkronisasi shop & VP..."
	if _sync_lb_ok or _sync_missions_ok or _sync_shop_ok:
		return "Ranking, leaderboard & battle pass tersinkron"
	return "Mode offline · memuat cache lokal"

func _ensure_http_nodes() -> void:
	if _http_sync == null:
		_http_sync = HTTPRequest.new()
		_http_sync.timeout = 8.0
		add_child(_http_sync)
		_http_sync.request_completed.connect(_on_sync_done)
	if _http_lb == null:
		_http_lb = HTTPRequest.new()
		_http_lb.timeout = 8.0
		add_child(_http_lb)
		_http_lb.request_completed.connect(_on_leaderboard_done)
	if _http_missions == null:
		_http_missions = HTTPRequest.new()
		_http_missions.timeout = 8.0
		add_child(_http_missions)
		_http_missions.request_completed.connect(_on_missions_done)
	if _http_claim == null:
		_http_claim = HTTPRequest.new()
		_http_claim.timeout = 8.0
		add_child(_http_claim)
		_http_claim.request_completed.connect(_on_claim_done)
	if _http_shop == null:
		_http_shop = HTTPRequest.new()
		_http_shop.timeout = 8.0
		add_child(_http_shop)
		_http_shop.request_completed.connect(_on_shop_done)
	if _http_shop_act == null:
		_http_shop_act = HTTPRequest.new()
		_http_shop_act.timeout = 8.0
		add_child(_http_shop_act)
		_http_shop_act.request_completed.connect(_on_shop_act_done)
	if _http_profile == null:
		_http_profile = HTTPRequest.new()
		_http_profile.timeout = 8.0
		add_child(_http_profile)
		_http_profile.request_completed.connect(_on_profile_sync_done)
	if _http_bootstrap == null:
		_http_bootstrap = HTTPRequest.new()
		_http_bootstrap.timeout = 8.0
		add_child(_http_bootstrap)
		_http_bootstrap.request_completed.connect(_on_bootstrap_done)
	if _http_mm == null:
		_http_mm = HTTPRequest.new()
		_http_mm.timeout = 6.0
		add_child(_http_mm)
		_http_mm.request_completed.connect(_on_matchmaking_done)

# Header JSON + token akun Google (bila sudah login). Server memakai token untuk mengenali pemain.
func _json_headers() -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json"])
	h.append_array(_auth_headers())
	return h

func _auth_headers() -> PackedStringArray:
	var ga: Node = get_node_or_null("/root/GoogleAuth")
	if ga != null and ga.has_method("auth_headers"):
		return ga.auth_headers()
	return PackedStringArray()

# Dipanggil GoogleAuth setelah login berhasil: pakai player_id akun (pulihkan data di HP baru) lalu muat ulang data server.
func on_account_linked(new_player_id: String, _restored: bool) -> void:
	var clean: String = new_player_id.strip_edges()
	if clean != "" and clean != player_id:
		player_id = clean
		owned_cosmetics = []
		_ensure_default_owned()
		_save_local()
	begin_startup_sync()
	bootstrap_profile(false)

func _ensure_player_id() -> void:
	if player_id.strip_edges() == "":
		var rnd: int = randi() % 1000000
		player_id = "cup-%d-%d" % [Time.get_unix_time_from_system(), rnd]
		_save_local()

func is_ai_id(pid: String) -> bool:
	return pid.strip_edges().begins_with(AI_ID_PREFIX)

func _ensure_ai_accounts() -> void:
	var by_id: Dictionary = {}
	for item in ai_accounts:
		if item is Dictionary:
			var pid: String = String((item as Dictionary).get("player_id", "")).strip_edges()
			if is_ai_id(pid):
				by_id[pid] = (item as Dictionary).duplicate(true)
	var normalized: Array = []
	for preset in AiAccountsCatalog.ACCOUNTS:
		var pd: Dictionary = preset as Dictionary
		var pid: String = String(pd["player_id"])
		var cur: Dictionary = by_id.get(pid, {}) as Dictionary
		var rp_val: int = maxi(0, int(cur.get("rank_points", int(pd["initial_rp"]))))
		normalized.append({
			"player_id": pid,
			"nickname": String(cur.get("nickname", String(pd["nickname"]))),
			"avatar_id": String(cur.get("avatar_id", String(pd["avatar_id"]))),
			"frame_id": String(cur.get("frame_id", String(pd["frame_id"]))),
			"avatar_color": clampi(int(cur.get("avatar_color", int(pd["avatar_color"]))), 0, 3),
			"rank_points": rp_val,
			"tier": _compute_tier(rp_val),
			"wins": maxi(0, int(cur.get("wins", 0))),
			"matches_played": maxi(0, int(cur.get("matches_played", 0))),
			"total_xp": maxi(0, int(cur.get("total_xp", 0))),
			"is_ai": true,
		})
	ai_accounts = normalized

# Minta 3 lawan AI acak terbaru dari server (GET /api/match) agar matchmaking selalu dinamis & live
func request_matchmaking_ai(count: int = 3) -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	if _http_mm == null:
		return
	_http_mm.cancel_request()
	var url: String = "%s/api/match?player_id=%s&count=%d" % [
		base_url,
		player_id.uri_encode(),
		clampi(count, 1, 6),
	]
	var err: int = _http_mm.request(url)
	if err != OK:
		matchmaking_ready.emit(false, [])

func _on_matchmaking_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		matchmaking_ready.emit(false, [])
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary) or not bool((parsed as Dictionary).get("ok", false)):
		matchmaking_ready.emit(false, [])
		return
	var opps_v: Variant = (parsed as Dictionary).get("opponents", [])
	if not (opps_v is Array) or (opps_v as Array).is_empty():
		matchmaking_ready.emit(false, [])
		return
	_ensure_ai_accounts()
	var clean_opps: Array = []
	for item in (opps_v as Array):
		if not (item is Dictionary):
			continue
		var d: Dictionary = (item as Dictionary).duplicate(true)
		var aid: String = String(d.get("player_id", "")).strip_edges()
		if not is_ai_id(aid):
			continue
		d["is_ai"] = true
		clean_opps.append(d)
		# Sinkronkan RP/tier terbaru dari server ke pool lokal
		for idx in range(ai_accounts.size()):
			var acc: Dictionary = ai_accounts[idx] as Dictionary
			if String(acc.get("player_id", "")) == aid:
				acc["rank_points"] = maxi(0, int(d.get("rank_points", acc["rank_points"])))
				acc["tier"] = String(d.get("tier", _compute_tier(int(acc["rank_points"]))))
				acc["wins"] = maxi(0, int(d.get("wins", acc["wins"])))
				acc["matches_played"] = maxi(0, int(d.get("matches_played", acc["matches_played"])))
				acc["total_xp"] = maxi(0, int(d.get("total_xp", acc["total_xp"])))
				ai_accounts[idx] = acc
				break
	if not clean_opps.is_empty():
		_prefetched_match_ai = clean_opps
		_save_local()
		matchmaking_ready.emit(true, clean_opps)
	else:
		matchmaking_ready.emit(false, [])

# Pilih N (default 3) akun AI: prioritaskan hasil random server (0ms prefetch), fallback lokal bila offline
func pick_match_ai_opponents(count: int = 3) -> Array:
	_ensure_ai_accounts()
	var want: int = clampi(count, 1, 6)
	if _prefetched_match_ai.size() >= want:
		var from_srv: Array = []
		for i in range(want):
			from_srv.append((_prefetched_match_ai[i] as Dictionary).duplicate(true))
		_prefetched_match_ai.clear()
		request_matchmaking_ai(want)
		return from_srv
	# Fallback offline / belum selesai fetch: acak dari 100 akun AI lokal & tetap panggil server untuk match berikutnya
	request_matchmaking_ai(want)
	var scored: Array = []
	for acc in ai_accounts:
		if not (acc is Dictionary):
			continue
		var d: Dictionary = (acc as Dictionary).duplicate(true)
		var rp_diff: float = float(absi(int(d.get("rank_points", 100)) - rank_points)) * 0.45
		var jitter: float = float(randi_range(0, 450))
		scored.append({"score": rp_diff + jitter, "acc": d})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)
	var picked: Array = []
	var lim: int = mini(want, scored.size())
	for i in range(lim):
		picked.append((scored[i]["acc"] as Dictionary).duplicate(true))
	return picked

# Simulasi pertandingan AI-vs-AI di background (offline-first) agar progres rank Top 100 selalu dinamis
func _simulate_local_background_ai_matches(exclude_ids: Dictionary, match_count: int = 2) -> void:
	_ensure_ai_accounts()
	var pool_idxs: Array = []
	for i in range(ai_accounts.size()):
		var acc: Dictionary = ai_accounts[i] as Dictionary
		var aid: String = String(acc.get("player_id", "")).strip_edges()
		if aid != "" and not exclude_ids.has(aid):
			pool_idxs.append(i)
	pool_idxs.shuffle()
	var actual_matches: int = mini(match_count, int(pool_idxs.size() / 4))
	for m in range(actual_matches):
		var grp: Array = []
		for k in range(4):
			var idx: int = int(pool_idxs[m * 4 + k])
			var acc: Dictionary = ai_accounts[idx] as Dictionary
			var perf: float = float(int(acc.get("rank_points", 100))) * 0.25 + float(randi_range(0, 240))
			grp.append({"idx": idx, "perf": perf})
		grp.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["perf"]) > float(b["perf"])
		)
		for pos_i in range(4):
			var placement_bg: int = pos_i + 1
			var idx: int = int(grp[pos_i]["idx"])
			var acc: Dictionary = ai_accounts[idx] as Dictionary
			var won_bg: bool = (placement_bg == 1)
			var k_bg: int = randi_range(3, 7) if placement_bg == 1 else (randi_range(1, 5) if placement_bg == 2 else (randi_range(0, 3) if placement_bg == 3 else randi_range(0, 2)))
			var b_bg: int = randi_range(1, 2) if placement_bg == 1 else (randi_range(0, 1) if placement_bg == 2 else 0)
			var delta: Dictionary = _compute_ai_match_delta("tdm", won_bg, placement_bg, k_bg, b_bg, 1.0, false)
			var next_rp: int = maxi(0, int(acc.get("rank_points", 100)) + int(delta["rp_delta"]))
			acc["rank_points"] = next_rp
			acc["tier"] = _compute_tier(next_rp)
			acc["wins"] = int(acc.get("wins", 0)) + (1 if won_bg else 0)
			acc["matches_played"] = int(acc.get("matches_played", 0)) + 1
			acc["total_xp"] = maxi(0, int(acc.get("total_xp", 0)) + int(delta["xp_delta"]))
			ai_accounts[idx] = acc

func _compute_ai_match_delta(mode_s: String, won_ai: bool, placement_ai: int, kills_ai: int, bases_ai: int, diff_mult: float, is_short: bool) -> Dictionary:
	if is_short:
		return {"rp_delta": 0, "xp_delta": 0}
	var pos: int = clampi(placement_ai, 1, 4)
	var is_win: bool = won_ai or pos == 1
	var k: int = clampi(kills_ai, 0, 50)
	var b: int = clampi(bases_ai, 0, 4)
	if is_win:
		var mode_base_rp: int = int(VP_MODE_BASE.get(mode_s, 20)) + 5
		var rp_d: int = int(round(float(mode_base_rp + k * 3 + b * 10) * diff_mult))
		var xp_d: int = int(round(float(65 + k * 12 + b * 25) * diff_mult))
		return {"rp_delta": rp_d, "xp_delta": xp_d}
	var place_base: int = 6 if pos == 2 else (-4 if pos == 3 else -10)
	var rp_l: int = maxi(-15, int(round(float(place_base + k * 2 + b * 5) * diff_mult)))
	var xp_l: int = int(round(float(20 + k * 8 + b * 15) * diff_mult))
	return {"rp_delta": rp_l, "xp_delta": xp_l}

# Gabungkan leaderboard server + 10 akun AI + akun pemain lokal (offline-first & live setelah setiap match)
func get_merged_leaderboard() -> Array:
	_ensure_player_id()
	_ensure_ai_accounts()
	var by_id: Dictionary = {}
	for row in cached_leaderboard:
		if not (row is Dictionary):
			continue
		var rd: Dictionary = (row as Dictionary).duplicate(true)
		var pid: String = String(rd.get("player_id", "")).strip_edges()
		if pid == "":
			continue
		rd["is_ai"] = bool(rd.get("is_ai", is_ai_id(pid)))
		by_id[pid] = rd

	var has_pending: bool = not pending_queue.is_empty()
	for acc in ai_accounts:
		if not (acc is Dictionary):
			continue
		var ad: Dictionary = (acc as Dictionary).duplicate(true)
		var aid: String = String(ad.get("player_id", "")).strip_edges()
		if aid == "":
			continue
		ad["is_ai"] = true
		if not by_id.has(aid) or has_pending:
			by_id[aid] = ad
		else:
			var existing: Dictionary = by_id[aid] as Dictionary
			if int(ad.get("matches_played", 0)) >= int(existing.get("matches_played", 0)):
				by_id[aid] = ad

	var me_row: Dictionary = {
		"player_id": player_id,
		"nickname": nickname if nickname.strip_edges() != "" else PlayerProfile.player_name(),
		"avatar_color": avatar_color,
		"avatar_id": avatar_id,
		"frame_id": frame_id,
		"rank_points": rank_points,
		"tier": _compute_tier(rank_points),
		"wins": local_wins,
		"matches_played": local_matches,
		"total_xp": local_xp,
		"is_ai": false,
	}
	by_id[player_id] = me_row

	var merged: Array = []
	for k in by_id.keys():
		merged.append(by_id[k])
	merged.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var rpa: int = int(a.get("rank_points", 0))
		var rpb: int = int(b.get("rank_points", 0))
		if rpa != rpb:
			return rpa > rpb
		var wa: int = int(a.get("wins", 0))
		var wb: int = int(b.get("wins", 0))
		if wa != wb:
			return wa > wb
		return int(a.get("total_xp", 0)) > int(b.get("total_xp", 0))
	)
	for i in range(merged.size()):
		var row_d: Dictionary = merged[i] as Dictionary
		var new_r: int = i + 1
		row_d["rank"] = new_r
		var rpid: String = String(row_d.get("player_id", "")).strip_edges()
		if _prev_leaderboard_ranks.has(rpid):
			row_d["rank_change"] = int(_prev_leaderboard_ranks[rpid]) - new_r
		else:
			row_d["rank_change"] = 0
	return merged

func snapshot_leaderboard_ranks(rows: Array = []) -> void:
	var src: Array = rows if not rows.is_empty() else get_merged_leaderboard()
	_prev_leaderboard_ranks.clear()
	for i in range(src.size()):
		if src[i] is Dictionary:
			var rpid: String = String((src[i] as Dictionary).get("player_id", "")).strip_edges()
			if rpid != "":
				_prev_leaderboard_ranks[rpid] = int((src[i] as Dictionary).get("rank", i + 1))

func set_profile(new_name: String, color_idx: int, new_avatar_id: String = "", new_frame_id: String = "") -> void:
	var clean: String = new_name.strip_edges().substr(0, 20)
	if clean != "":
		nickname = clean
	avatar_color = clampi(color_idx, 0, 3)
	if new_avatar_id.strip_edges() != "":
		avatar_id = new_avatar_id.strip_edges().substr(0, 24)
	if new_frame_id.strip_edges() != "":
		frame_id = new_frame_id.strip_edges().substr(0, 24)
	_save_local()

func sync_profile_to_server() -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	if _http_profile == null:
		return
	_http_profile.cancel_request()
	var headers := _json_headers()
	var body_str: String = JSON.stringify({
		"player_id": player_id,
		"nickname": nickname,
		"avatar_color": avatar_color,
		"avatar_id": avatar_id,
		"frame_id": frame_id,
	})
	var err: int = _http_profile.request(base_url + "/api/profile", headers, HTTPClient.METHOD_POST, body_str)
	if err != OK:
		profile_synced.emit(false, {})

func bootstrap_profile(force_reroll: bool = false) -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	if _http_bootstrap == null:
		profile_bootstrapped.emit(false, {})
		return
	_http_bootstrap.cancel_request()
	_bootstrap_is_reroll = force_reroll
	var headers := _json_headers()
	var body_str: String = JSON.stringify({
		"player_id": player_id,
		"avatar_color": avatar_color,
		"avatar_id": PlayerProfile.avatar_id(),
		"frame_id": PlayerProfile.frame_id(),
		"reroll": force_reroll,
	})
	var err: int = _http_bootstrap.request(base_url + "/api/bootstrap", headers, HTTPClient.METHOD_POST, body_str)
	if err != OK:
		_bootstrap_is_reroll = false
		profile_bootstrapped.emit(false, {})

func _on_bootstrap_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var was_reroll: bool = _bootstrap_is_reroll
	_bootstrap_is_reroll = false
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		profile_bootstrapped.emit(false, {})
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary) or not bool((parsed as Dictionary).get("ok", false)):
		profile_bootstrapped.emit(false, {})
		return
	var pl_v: Variant = (parsed as Dictionary).get("player", {})
	if not (pl_v is Dictionary):
		profile_bootstrapped.emit(false, {})
		return
	var pl: Dictionary = pl_v as Dictionary
	if was_reroll or PlayerProfile.is_auto_generated():
		var nick: String = String(pl.get("nickname", "")).strip_edges().substr(0, PlayerProfile.MAX_NAME)
		var aid: String = String(pl.get("avatar_id", "")).strip_edges()
		var fid: String = String(pl.get("frame_id", "")).strip_edges()
		if nick == "":
			nick = PlayerProfile.player_name()
		if aid == "":
			aid = PlayerProfile.avatar_id()
		if fid == "":
			fid = PlayerProfile.frame_id()
		PlayerProfile.apply_bootstrapped_profile(nick, aid, fid, true)
		nickname = PlayerProfile.player_name()
		avatar_id = PlayerProfile.avatar_id()
		frame_id = PlayerProfile.frame_id()
		_save_local()
	profile_synced.emit(true, pl)
	profile_bootstrapped.emit(true, pl)

func _on_profile_sync_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		profile_synced.emit(false, {})
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) == TYPE_DICTIONARY and bool((parsed as Dictionary).get("ok", false)):
		var pl: Dictionary = (parsed as Dictionary).get("player", {})
		profile_synced.emit(true, pl)
	else:
		profile_synced.emit(false, {})

func _get_day_key_wib() -> String:
	var wib_unix: int = int(Time.get_unix_time_from_system()) + 7 * 3600
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(wib_unix)
	return "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 12)), int(dt.get("day", 1))]

func _ensure_local_daily_missions() -> void:
	var dk: String = _get_day_key_wib()
	if day_key_wib != dk or daily_missions.is_empty():
		day_key_wib = dk
		daily_missions = [
			{"mission_id": "win_any", "title": "Menangkan 1 Pertandingan", "target": 1, "progress": 0, "reward_xp": 60, "reward_rp": 20, "claimed": 0},
			{"mission_id": "destroy_obj", "title": "Hancurkan 2 Markas atau 1 Boss Tengah", "target": 2, "progress": 0, "reward_xp": 75, "reward_rp": 25, "claimed": 0},
			{"mission_id": "elim_rivals", "title": "Kalahkan 4 Unit Lawan", "target": 4, "progress": 0, "reward_xp": 55, "reward_rp": 18, "claimed": 0},
		]

func record_match_result(report: Dictionary) -> Dictionary:
	_ensure_player_id()
	_ensure_local_daily_missions()

	var won: bool = bool(report.get("won", false))
	var xp_delta: int = int(report.get("xp_delta", 20 if won else 5))
	var kills: int = maxi(0, int(report.get("kills", 0)))
	var bases_destroyed: int = maxi(0, int(report.get("bases_destroyed", 0)))
	var boss_kills: int = maxi(0, int(report.get("boss_kills", 0)))
	var mode_s: String = String(report.get("mode", "tdm")).strip_edges().to_lower()
	var map_s: String = String(report.get("map_id", "island"))
	var diff_s: String = String(report.get("difficulty", "normal"))
	var duration_s: int = maxi(0, int(report.get("duration_s", 0)))
	var placement: int = maxi(0, int(report.get("placement", 0)))
	var assists: int = maxi(0, int(report.get("assists", 0)))
	var match_id: String = String(report.get("match_id", "%s-%d" % [player_id, Time.get_ticks_msec()]))
	var diff_mult: float = _difficulty_mult(diff_s)
	var pos_vp: int = _placement_bonus_vp(mode_s, placement)
	var pos_rp: int = int(round(float(pos_vp) * 0.75)) if pos_vp > 0 else 0
	var is_short_match: bool = duration_s > 0 and duration_s < 60
	var scaled_xp: int = 0 if is_short_match else int(round(float(xp_delta) * diff_mult))

	local_xp = maxi(0, local_xp + scaled_xp)
	local_matches += 1
	if won:
		local_wins += 1
	total_kills += kills
	total_deaths += maxi(0, int(report.get("deaths", 0)))

	var mode_base_rp: int = int(VP_MODE_BASE.get(mode_s, 20)) + 5
	var rp_before_human: int = rank_points
	var rp_delta: int = 0
	if not is_short_match:
		if won:
			rp_delta = int(round(float(mode_base_rp + kills * 3 + assists * 1 + bases_destroyed * 10 + boss_kills * 12 + pos_rp) * diff_mult))
		else:
			rp_delta = maxi(-15, int(round(float(-10 + kills * 2 + assists * 1 + bases_destroyed * 5 + pos_rp) * diff_mult)))
	rank_points = maxi(0, rank_points + rp_delta)
	var tier_before: String = tier
	tier = _compute_tier(rank_points)

	# Perkiraan VP lokal (aturan sama dengan server; angka resmi menyusul saat sinkron)
	streak = (streak + 1) if won else 0
	best_streak = maxi(best_streak, streak)
	var vp_delta: int = 0
	if not is_short_match:
		if won:
			vp_delta = int(round(float(int(VP_MODE_BASE.get(mode_s, 15))) * diff_mult)) \
				+ int(round(float(mini(kills * 5, 25)) * diff_mult)) \
				+ int(round(float(bases_destroyed * 10) * diff_mult)) \
				+ int(round(float(boss_kills * 10) * diff_mult)) \
				+ pos_vp
			if bool(report.get("mvp", false)):
				vp_delta += 10
			if streak == 3:
				vp_delta += 10
			elif streak >= 5 and streak % 5 == 0:
				vp_delta += 25
		else:
			var base_loss: float = (3.0 + float(pos_vp) * 0.5) if pos_vp > 0 else 3.0
			vp_delta = maxi(1, int(round(base_loss * diff_mult)))
	vp_total += vp_delta

	var r_list: Variant = report.get("rivals", [])
	if r_list is Array:
		for rv in r_list:
			if rv is Dictionary:
				var opp_id: String = String(rv.get("opponent_id", "")).strip_edges()
				if opp_id == "" or opp_id == player_id:
					continue
				var opp_name: String = String(rv.get("opponent_name", opp_id))
				var entry: Dictionary = rivals_local.get(opp_id, {
					"opponent_id": opp_id,
					"opponent_name": opp_name,
					"wins": 0,
					"losses": 0,
					"kills_on_opp": 0,
					"deaths_by_opp": 0,
				})
				entry["opponent_name"] = opp_name
				entry["wins"] = int(entry.get("wins", 0)) + (1 if bool(rv.get("won", won)) else 0)
				entry["losses"] = int(entry.get("losses", 0)) + (0 if bool(rv.get("won", won)) else 1)
				entry["kills_on_opp"] = int(entry.get("kills_on_opp", 0)) + maxi(0, int(rv.get("kills_on_opp", 0)))
				entry["deaths_by_opp"] = int(entry.get("deaths_by_opp", 0)) + maxi(0, int(rv.get("deaths_by_opp", 0)))
				rivals_local[opp_id] = entry

	var obj_delta: int = maxi(maxi(0, int(report.get("objectives", 0))), bases_destroyed + boss_kills)
	var missions_changed: bool = false
	for m in daily_missions:
		if not (m is Dictionary):
			continue
		var mid: String = String(m.get("mission_id", "")).strip_edges().to_lower()
		var mode_filter: String = String(m.get("mode_filter", "")).strip_edges().to_lower()
		if mode_filter == "":
			if mid.begins_with("play_"):
				mode_filter = mid.substr(5)
			elif mid.begins_with("win_") and mid != "win_any":
				mode_filter = mid.substr(4)
			elif mid.begins_with("br_"):
				mode_filter = "br"
			elif mid.begins_with("racing_"):
				mode_filter = "racing"
			elif mid.begins_with("cupball_"):
				mode_filter = "cupball"
			elif mid.begins_with("survival_"):
				mode_filter = "survival"
			elif mid.begins_with("flags_"):
				mode_filter = "flags"
			elif mid.begins_with("bomb_"):
				mode_filter = "bomb"
			elif mid.begins_with("fortress_"):
				mode_filter = "fortress"
			elif mid.begins_with("tank_"):
				mode_filter = "tank"
			elif mid.begins_with("bossraid_"):
				mode_filter = "bossraid"
			elif mid.begins_with("koth_"):
				mode_filter = "koth"
		if mode_filter != "" and mode_filter != mode_s:
			continue
		var metric: String = String(m.get("metric", "")).strip_edges().to_lower()
		if metric == "":
			if mid.begins_with("play_"):
				metric = "matches"
			elif mid.begins_with("win_"):
				metric = "wins"
			elif mid.find("_top3") >= 0 or mid.find("_podium") >= 0:
				metric = "podium_top3"
			elif mid.find("_kills_") >= 0 or mid == "elim_rivals":
				metric = "kills"
			elif mid == "destroy_obj":
				metric = "objectives"
		var tgt: int = maxi(1, int(m.get("target", 1)))
		var prog: int = int(m.get("progress", 0))
		var inc: int = 0
		if metric == "matches":
			inc = 1
		elif metric == "wins" and won:
			inc = 1
		elif metric == "podium_top3" and placement >= 1 and placement <= 3:
			inc = 1
		elif metric == "objectives" and obj_delta > 0:
			inc = obj_delta
		elif metric == "kills" and kills > 0:
			inc = kills
		elif metric == "bases" and bases_destroyed > 0:
			inc = bases_destroyed
		elif metric == "bosses" and boss_kills > 0:
			inc = boss_kills
		elif mid == "win_any" and won:
			inc = 1
		elif mid == "destroy_obj" and obj_delta > 0:
			inc = obj_delta
		elif mid == "elim_rivals" and kills > 0:
			inc = kills
		if inc > 0:
			var next_prog: int = mini(tgt, prog + inc)
			if next_prog != prog:
				m["progress"] = next_prog
				missions_changed = true

	# Proses akun AI yang ikut bertanding pada match 4-tim (1 Human + 3 AI) agar RP AI ikut push rank
	_ensure_ai_accounts()
	snapshot_leaderboard_ranks()
	var ai_participants_payload: Array = []
	var match_standings: Array = []
	var ai_raw: Variant = report.get("ai_participants", [])
	var participated_ai_ids: Dictionary = {}
	if ai_raw is Array and not (ai_raw as Array).is_empty():
		var human_place: int = clampi(placement, 1, 4) if placement > 0 else (1 if won else 4)
		match_standings.append({
			"player_id": player_id,
			"nickname": nickname if nickname.strip_edges() != "" else PlayerProfile.player_name(),
			"is_ai": false,
			"is_human": true,
			"team": 0,
			"color_idx": clampi(int(report.get("human_team_color", avatar_color)), 0, 3),
			"placement": human_place,
			"kills": kills,
			"bases_destroyed": bases_destroyed,
			"rp_before": rp_before_human,
			"rp_after": rank_points,
			"rp_delta": rp_delta,
			"tier": tier,
			"tier_up": tier != tier_before and _tier_rank(tier) > _tier_rank(tier_before),
		})
		for ai_v in (ai_raw as Array):
			if not (ai_v is Dictionary):
				continue
			var aid_d: Dictionary = ai_v as Dictionary
			var ai_id: String = String(aid_d.get("player_id", "")).strip_edges()
			if not is_ai_id(ai_id):
				continue
			participated_ai_ids[ai_id] = true
			var ai_team: int = clampi(int(aid_d.get("team", 1)), 1, 3)
			var ai_color: int = clampi(int(aid_d.get("color_idx", ai_team)), 0, 3)
			var ai_kills: int = clampi(int(aid_d.get("kills", 0)), 0, 50)
			var ai_bases: int = clampi(int(aid_d.get("bases_destroyed", 0)), 0, 4)
			var ai_place: int = clampi(int(aid_d.get("placement", 4)), 1, 4)
			var ai_won: bool = bool(aid_d.get("won", ai_place == 1)) or ai_place == 1
			var ai_delta: Dictionary = _compute_ai_match_delta(mode_s, ai_won, ai_place, ai_kills, ai_bases, diff_mult, is_short_match)
			var ai_rp_d: int = int(ai_delta["rp_delta"])
			var ai_xp_d: int = int(ai_delta["xp_delta"])

			var ai_nick: String = String(aid_d.get("nickname", ai_id))
			var ai_rp_before: int = 100
			var ai_rp_after: int = 100
			var ai_tier_before: String = "Rookie C"
			var ai_tier_after: String = "Rookie C"
			for idx in range(ai_accounts.size()):
				var acc: Dictionary = ai_accounts[idx] as Dictionary
				if String(acc.get("player_id", "")) == ai_id:
					ai_nick = String(acc.get("nickname", ai_nick))
					ai_rp_before = int(acc.get("rank_points", 100))
					ai_tier_before = String(acc.get("tier", _compute_tier(ai_rp_before)))
					ai_rp_after = maxi(0, ai_rp_before + ai_rp_d)
					ai_tier_after = _compute_tier(ai_rp_after)
					acc["rank_points"] = ai_rp_after
					acc["tier"] = ai_tier_after
					acc["wins"] = int(acc.get("wins", 0)) + (1 if ai_won else 0)
					acc["matches_played"] = int(acc.get("matches_played", 0)) + 1
					acc["total_xp"] = maxi(0, int(acc.get("total_xp", 0)) + ai_xp_d)
					ai_accounts[idx] = acc
					break

			ai_participants_payload.append({
				"player_id": ai_id,
				"nickname": ai_nick,
				"team": ai_team,
				"color_idx": ai_color,
				"won": ai_won,
				"placement": ai_place,
				"kills": ai_kills,
				"bases_destroyed": ai_bases,
			})
			match_standings.append({
				"player_id": ai_id,
				"nickname": ai_nick,
				"is_ai": true,
				"is_human": false,
				"team": ai_team,
				"color_idx": ai_color,
				"placement": ai_place,
				"kills": ai_kills,
				"bases_destroyed": ai_bases,
				"rp_before": ai_rp_before,
				"rp_after": ai_rp_after,
				"rp_delta": ai_rp_d,
				"tier": ai_tier_after,
				"tier_up": ai_tier_after != ai_tier_before and _tier_rank(ai_tier_after) > _tier_rank(ai_tier_before),
			})
		match_standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var pa: int = int(a.get("placement", 4))
			var pb: int = int(b.get("placement", 4))
			if pa != pb:
				return pa < pb
			return int(a.get("rp_delta", 0)) > int(b.get("rp_delta", 0))
		)
		if not is_short_match:
			_simulate_local_background_ai_matches(participated_ai_ids, 2)

	var history_item: Dictionary = {
		"match_id": match_id,
		"mode": mode_s,
		"map_id": map_s,
		"won": won,
		"xp_delta": scaled_xp,
		"rp_delta": rp_delta,
		"vp_delta": vp_delta,
		"streak": streak,
		"tier": tier,
		"mvp": bool(report.get("mvp", false)),
		"tier_up": tier != tier_before and _tier_rank(tier) > _tier_rank(tier_before),
		"confirmed": false,
		"kills": kills,
		"bases_destroyed": bases_destroyed,
		"placement": placement,
		"match_standings": match_standings,
		"ts": Time.get_unix_time_from_system(),
	}
	match_history_local.push_front(history_item)
	if match_history_local.size() > 50:
		match_history_local.resize(50)

	var payload: Dictionary = {
		"match_id": match_id,
		"player_id": player_id,
		"nickname": nickname,
		"avatar_color": avatar_color,
		"avatar_id": avatar_id,
		"frame_id": frame_id,
		"mode": mode_s,
		"map_id": map_s,
		"won": won,
		"xp_delta": xp_delta,
		"kills": kills,
		"bases_destroyed": bases_destroyed,
		"boss_kills": boss_kills,
		"team_kills": maxi(0, int(report.get("team_kills", 0))),
		"deaths": maxi(0, int(report.get("deaths", 0))),
		"assists": assists,
		"objectives": maxi(0, int(report.get("objectives", 0))),
		"placement": placement,
		"mvp": bool(report.get("mvp", false)),
		"difficulty": diff_s,
		"duration_s": duration_s,
		"rivals": r_list if r_list is Array else [],
		"ai_participants": ai_participants_payload,
	}
	pending_queue.append(payload)
	if pending_queue.size() > 100:
		pending_queue.pop_front()

	_save_local()
	if missions_changed:
		missions_loaded.emit(true, daily_missions, day_key_wib)
	flush_queue()
	return history_item

func _tier_rank(t: String) -> int:
	return [
		"Rookie C", "Rookie B", "Rookie A",
		"Veteran C", "Veteran B", "Veteran A",
		"Elite C", "Elite B", "Elite A",
		"Pro C", "Pro B", "Pro A",
		"Master C", "Master B", "Master A",
		"Grand Master C", "Grand Master B", "Grand Master A",
		"Legendary"
	].find(t)

func flush_queue() -> void:
	_ensure_http_nodes()
	if _is_flushing or pending_queue.is_empty() or _http_sync == null:
		return
	_is_flushing = true
	var item: Dictionary = pending_queue[0]
	var headers := _json_headers()
	var body_str: String = JSON.stringify(item)
	var endpoint_url: String = base_url + "/api/match"
	var err: int = _http_sync.request(endpoint_url, headers, HTTPClient.METHOD_POST, body_str)
	if err != OK:
		_is_flushing = false
		sync_completed.emit(false, {"error": "request_failed"})

func _on_sync_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_flushing = false
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		sync_completed.emit(false, {"code": code, "pending": pending_queue.size()})
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not pending_queue.is_empty():
		pending_queue.pop_front()
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		if d.has("rank_points"):
			rank_points = int(d["rank_points"])
		if d.has("tier"):
			tier = String(d["tier"])
		if d.has("vp_total"):
			vp_total = int(d["vp_total"])
		if d.has("streak"):
			streak = int(d["streak"])
		if d.has("best_streak"):
			best_streak = int(d["best_streak"])
		# angka resmi server menggantikan perkiraan pada riwayat pertandingan terkait
		var mid_s: String = String(d.get("match_id", ""))
		for hi in match_history_local:
			if hi is Dictionary and String(hi.get("match_id", "")) == mid_s:
				if d.has("vp_delta"):
					hi["vp_delta"] = int(d["vp_delta"])
				if d.has("rp_delta"):
					hi["rp_delta"] = int(d["rp_delta"])
				if d.has("xp_delta"):
					hi["xp_delta"] = int(d["xp_delta"])
				hi["confirmed"] = true
				break
		if d.has("season"):
			active_season = String(d["season"])
		for upd_key in ["ai_updates", "ai_bg_updates"]:
			if d.has(upd_key) and d[upd_key] is Array:
				_ensure_ai_accounts()
				for au in (d[upd_key] as Array):
					if not (au is Dictionary):
						continue
					var aud: Dictionary = au as Dictionary
					var auid: String = String(aud.get("player_id", "")).strip_edges()
					for idx in range(ai_accounts.size()):
						var acc: Dictionary = ai_accounts[idx] as Dictionary
						if String(acc.get("player_id", "")) == auid:
							if aud.has("rp_after"):
								acc["rank_points"] = maxi(0, int(aud["rp_after"]))
							if aud.has("tier"):
								acc["tier"] = String(aud["tier"])
							else:
								acc["tier"] = _compute_tier(int(acc.get("rank_points", 100)))
							ai_accounts[idx] = acc
							break
		if d.has("missions") and d["missions"] is Array:
			daily_missions = d["missions"]
		_save_local()
		sync_completed.emit(true, d)
		request_matchmaking_ai(3)
	else:
		_save_local()
		sync_completed.emit(true, {})
	if not pending_queue.is_empty():
		flush_queue()

func fetch_leaderboard(limit: int = 25) -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	if _http_lb == null:
		_sync_lb_done = true
		leaderboard_loaded.emit(false, {"leaderboard": cached_leaderboard})
		return
	_http_lb.cancel_request()
	var lb_url: String = "%s/api/leaderboard?limit=%d&player_id=%s" % [
		base_url,
		clampi(limit, 1, 100),
		player_id.uri_encode(),
	]
	var err: int = _http_lb.request(lb_url)
	if err != OK:
		_sync_lb_done = true
		leaderboard_loaded.emit(false, {"leaderboard": cached_leaderboard})

func _on_leaderboard_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_sync_lb_done = true
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		leaderboard_loaded.emit(false, {"leaderboard": cached_leaderboard})
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		_sync_lb_ok = true
		last_server_sync_unix = int(Time.get_unix_time_from_system())
		if d.has("leaderboard") and d["leaderboard"] is Array:
			if not cached_leaderboard.is_empty() and _prev_leaderboard_ranks.is_empty():
				snapshot_leaderboard_ranks()
			cached_leaderboard = d["leaderboard"]
			if pending_queue.is_empty():
				_ensure_ai_accounts()
				for row in cached_leaderboard:
					if not (row is Dictionary):
						continue
					var rd: Dictionary = row as Dictionary
					var rpid: String = String(rd.get("player_id", "")).strip_edges()
					if not is_ai_id(rpid):
						continue
					for idx in range(ai_accounts.size()):
						var acc: Dictionary = ai_accounts[idx] as Dictionary
						if String(acc.get("player_id", "")) == rpid:
							acc["rank_points"] = maxi(0, int(rd.get("rank_points", acc["rank_points"])))
							acc["tier"] = String(rd.get("tier", _compute_tier(int(acc["rank_points"]))))
							acc["wins"] = maxi(0, int(rd.get("wins", acc["wins"])))
							acc["matches_played"] = maxi(0, int(rd.get("matches_played", acc["matches_played"])))
							acc["total_xp"] = maxi(0, int(rd.get("total_xp", acc["total_xp"])))
							ai_accounts[idx] = acc
							break
		if d.has("season") and d["season"] is Dictionary:
			var s_dict: Dictionary = d["season"] as Dictionary
			active_season = String(s_dict.get("season_id", active_season))
			var st: String = String(s_dict.get("title", "")).strip_edges()
			if st != "":
				active_season_title = st
			var ea: String = String(s_dict.get("ends_at", "")).strip_edges()
			if ea != "":
				season_ends_at = ea
		if d.has("player") and d["player"] is Dictionary:
			var ps: Dictionary = d["player"] as Dictionary
			var no_pending: bool = pending_queue.is_empty()
			if no_pending:
				rank_points = int(ps.get("rank_points", rank_points))
				var srv_tier: String = String(ps.get("tier", tier)).strip_edges()
				if srv_tier != "":
					tier = srv_tier
			var srv_xp: int = int(ps.get("total_xp", local_xp))
			local_xp = srv_xp if no_pending else maxi(local_xp, srv_xp)
			var srv_wins: int = int(ps.get("lifetime_wins", ps.get("season_wins", local_wins)))
			local_wins = srv_wins if no_pending else maxi(local_wins, srv_wins)
			var srv_matches: int = int(ps.get("lifetime_matches", ps.get("season_matches", local_matches)))
			local_matches = srv_matches if no_pending else maxi(local_matches, srv_matches)
			if ps.has("vp_total"):
				var srv_vp: int = maxi(0, int(ps["vp_total"]))
				vp_total = srv_vp if no_pending else maxi(vp_total, srv_vp)
			if ps.has("streak") and no_pending:
				streak = maxi(0, int(ps["streak"]))
			if ps.has("best_streak"):
				best_streak = maxi(best_streak, int(ps["best_streak"]))
		if d.has("rivals") and d["rivals"] is Array:
			for rv in (d["rivals"] as Array):
				if rv is Dictionary:
					var rvd: Dictionary = rv as Dictionary
					var opp_id: String = String(rvd.get("opponent_id", "")).strip_edges()
					if opp_id == "" or opp_id == player_id:
						continue
					rivals_local[opp_id] = {
						"opponent_id": opp_id,
						"opponent_name": String(rvd.get("opponent_name", opp_id)),
						"wins": maxi(0, int(rvd.get("wins", 0))),
						"losses": maxi(0, int(rvd.get("losses", 0))),
						"kills_on_opp": maxi(0, int(rvd.get("kills_on_opp", 0))),
						"deaths_by_opp": maxi(0, int(rvd.get("deaths_by_opp", 0))),
					}
		_save_local()
		leaderboard_loaded.emit(true, d)
	else:
		leaderboard_loaded.emit(false, {"leaderboard": cached_leaderboard})

func fetch_missions() -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	_ensure_local_daily_missions()
	if _http_missions == null:
		_sync_missions_done = true
		missions_loaded.emit(false, daily_missions, day_key_wib)
		return
	_http_missions.cancel_request()
	var m_url: String = "%s/api/missions?player_id=%s" % [base_url, player_id.uri_encode()]
	var err: int = _http_missions.request(m_url, _auth_headers())
	if err != OK:
		_sync_missions_done = true
		missions_loaded.emit(false, daily_missions, day_key_wib)

func _on_missions_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_sync_missions_done = true
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		missions_loaded.emit(false, daily_missions, day_key_wib)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		_sync_missions_ok = true
		last_server_sync_unix = int(Time.get_unix_time_from_system())
		if d.has("missions") and d["missions"] is Array:
			daily_missions = d["missions"]
		if d.has("day_key"):
			day_key_wib = String(d["day_key"])
		if d.has("season") and d["season"] is Dictionary:
			var ms_dict: Dictionary = d["season"] as Dictionary
			active_season = String(ms_dict.get("season_id", active_season))
			var mst: String = String(ms_dict.get("title", "")).strip_edges()
			if mst != "":
				active_season_title = mst
			var mea: String = String(ms_dict.get("ends_at", "")).strip_edges()
			if mea != "":
				season_ends_at = mea
		_save_local()
		missions_loaded.emit(true, daily_missions, day_key_wib)
	else:
		missions_loaded.emit(false, daily_missions, day_key_wib)

func _claim_mission_offline(mission_id: String) -> bool:
	var cid: String = mission_id.strip_edges()
	if cid == "":
		return false
	for i in range(daily_missions.size()):
		if not (daily_missions[i] is Dictionary):
			continue
		var m: Dictionary = daily_missions[i] as Dictionary
		if String(m.get("mission_id", "")) != cid:
			continue
		if int(m.get("claimed", 0)) == 1:
			return false
		if int(m.get("progress", 0)) < int(m.get("target", 1)):
			return false
		var rxp: int = maxi(0, int(m.get("reward_xp", 50)))
		var rrp: int = maxi(0, int(m.get("reward_rp", 15)))
		m["claimed"] = 1
		daily_missions[i] = m
		local_xp += rxp
		rank_points += rrp
		tier = _compute_tier(rank_points)
		vp_total += 15
		var dlc_node: Node = get_node_or_null("/root/DlcManager")
		if dlc_node != null and dlc_node.has_method("get_packages"):
			var pkgs: Array = dlc_node.call("get_packages") as Array
			var got_dlc: bool = false
			for item in pkgs:
				if not (item is Dictionary):
					continue
				var pd: Dictionary = item as Dictionary
				if int(pd.get("active", 1)) != 1:
					continue
				if String(pd.get("unlock_type", "free")).strip_edges().to_lower() != "mission":
					continue
				var param: String = String(pd.get("unlock_param", "")).strip_edges()
				if param == "" or param.to_lower() == "any_daily" or param == cid:
					var gid: String = String(pd.get("id", "")).strip_edges().to_lower()
					if gid != "":
						var inv_id: String = "dlc_" + gid
						if not owned_cosmetics.has(inv_id):
							owned_cosmetics.append(inv_id)
							got_dlc = true
			if got_dlc and dlc_node.has_method("notify_unlock_changed"):
				dlc_node.call("notify_unlock_changed")
		# Gift otomatis item Racing eksklusif misi harian (Hot Rod + Gold Rims)
		var got_rc: bool = false
		for rc_gift in ["rc_car_retro", "rc_acc_gold_rims"]:
			if not owned_cosmetics.has(rc_gift):
				owned_cosmetics.append(rc_gift)
				got_rc = true
		if got_rc and dlc_node != null and dlc_node.has_method("notify_unlock_changed"):
			dlc_node.call("notify_unlock_changed")
		_save_local()
		mission_claimed.emit(true, cid, rxp, rrp)
		return true
	return false

func claim_mission(mission_id: String) -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	var cid: String = mission_id.strip_edges()
	if cid == "":
		return
	if _http_claim == null:
		if not _claim_mission_offline(cid):
			mission_claimed.emit(false, cid, 0, 0)
		return
	_pending_claim_id = cid
	var headers := _json_headers()
	var body_str: String = JSON.stringify({"player_id": player_id, "mission_id": cid})
	var err: int = _http_claim.request(base_url + "/api/missions", headers, HTTPClient.METHOD_POST, body_str)
	if err != OK:
		_pending_claim_id = ""
		if not _claim_mission_offline(cid):
			mission_claimed.emit(false, cid, 0, 0)

func _on_claim_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var cid: String = _pending_claim_id
	_pending_claim_id = ""
	if result != HTTPRequest.RESULT_SUCCESS or code == 0 or code >= 500:
		if not _claim_mission_offline(cid):
			mission_claimed.emit(false, cid, 0, 0)
		return
	if code < 200 or code >= 300:
		mission_claimed.emit(false, cid, 0, 0)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		if d.has("missions") and d["missions"] is Array:
			daily_missions = d["missions"]
		if d.has("rank_points"):
			rank_points = int(d["rank_points"])
		if d.has("tier"):
			tier = String(d["tier"])
		var rxp: int = int(d.get("reward_xp", 0))
		var rrp: int = int(d.get("reward_rp", 0))
		local_xp += rxp
		if d.has("gifted_dlcs") and d["gifted_dlcs"] is Array:
			var got_dlc: bool = false
			for g in (d["gifted_dlcs"] as Array):
				if g is Dictionary:
					var gid: String = String((g as Dictionary).get("id", "")).strip_edges().to_lower()
					if gid != "":
						var inv_id: String = "dlc_" + gid
						if not owned_cosmetics.has(inv_id):
							owned_cosmetics.append(inv_id)
							got_dlc = true
			if got_dlc:
				var dlc_node: Node = get_node_or_null("/root/DlcManager")
				if dlc_node != null and dlc_node.has_method("notify_unlock_changed"):
					dlc_node.call("notify_unlock_changed")
		_save_local()
		mission_claimed.emit(true, String(d.get("claimed_mission", "")), rxp, rrp)
	else:
		mission_claimed.emit(false, "", 0, 0)

static func _difficulty_mult(diff_s: String) -> float:
	var d: String = diff_s.strip_edges().to_lower()
	if d == "easy" or d == "mudah":
		return 0.5
	if d == "hard" or d == "sulit":
		return 1.25
	return 1.0

static func _placement_bonus_vp(mode_s: String, placement: int) -> int:
	if placement <= 0:
		return 0
	if mode_s == "br":
		if placement == 1:
			return 20
		if placement <= 3:
			return 12
		if placement <= 8:
			return 6
		return 0
	if mode_s == "racing":
		if placement == 1:
			return 15
		if placement == 2:
			return 10
		if placement == 3:
			return 6
		return 0
	if mode_s == "survival":
		if placement >= 10:
			return 15
		if placement >= 6:
			return 10
		if placement >= 3:
			return 5
		return 0
	return 0

static func _compute_tier(rp: int) -> String:
	if rp >= 2200:
		return "Legendary"
	if rp >= 2050:
		return "Grand Master A"
	if rp >= 1900:
		return "Grand Master B"
	if rp >= 1750:
		return "Grand Master C"
	if rp >= 1600:
		return "Master A"
	if rp >= 1450:
		return "Master B"
	if rp >= 1300:
		return "Master C"
	if rp >= 1150:
		return "Pro A"
	if rp >= 1000:
		return "Pro B"
	if rp >= 850:
		return "Pro C"
	if rp >= 700:
		return "Elite A"
	if rp >= 560:
		return "Elite B"
	if rp >= 420:
		return "Elite C"
	if rp >= 300:
		return "Veteran A"
	if rp >= 200:
		return "Veteran B"
	if rp >= 120:
		return "Veteran C"
	if rp >= 60:
		return "Rookie A"
	if rp >= 25:
		return "Rookie B"
	return "Rookie C"

static func tier_badge(t_name: String) -> String:
	var s: String = t_name.strip_edges()
	if s.begins_with("Legendary"):
		return "👑"
	if s.begins_with("Grand Master"):
		return "🔱"
	if s.begins_with("Master"):
		return "⚔️"
	if s.begins_with("Pro"):
		return "💎"
	if s.begins_with("Elite"):
		return "🔥"
	if s.begins_with("Veteran"):
		return "🛡️"
	return "🌱"

static func format_tier_badge(t_name: String) -> String:
	var s: String = t_name.strip_edges()
	if s == "":
		s = "Rookie C"
	return "%s %s" % [tier_badge(s), s]

static func _compute_level(xp: int) -> int:
	var lv: int = 1
	var req: int = 100
	var rem: int = maxi(0, xp)
	while rem >= req and lv < 999:
		rem -= req
		lv += 1
		req += 50
	return lv


static func next_tier_info(rp: int) -> Dictionary:
	var pts: int = maxi(0, rp)
	var thresholds: Array = [
		[0, "Rookie C"],
		[25, "Rookie B"],
		[60, "Rookie A"],
		[120, "Veteran C"],
		[200, "Veteran B"],
		[300, "Veteran A"],
		[420, "Elite C"],
		[560, "Elite B"],
		[700, "Elite A"],
		[850, "Pro C"],
		[1000, "Pro B"],
		[1150, "Pro A"],
		[1300, "Master C"],
		[1450, "Master B"],
		[1600, "Master A"],
		[1750, "Grand Master C"],
		[1900, "Grand Master B"],
		[2050, "Grand Master A"],
		[2200, "Legendary"],
	]
	var cur_min: int = 0
	var cur_tier: String = "Rookie C"
	for i in range(thresholds.size()):
		var row: Array = thresholds[i]
		var t_pts: int = int(row[0])
		var t_name: String = String(row[1])
		if pts >= t_pts:
			cur_min = t_pts
			cur_tier = t_name
		else:
			var span: int = maxi(1, t_pts - cur_min)
			var ratio: float = clampf(float(pts - cur_min) / float(span), 0.0, 1.0)
			return {
				"current_tier": cur_tier,
				"next_tier": t_name,
				"remaining_rp": maxi(0, t_pts - pts),
				"ratio": ratio,
				"is_max": false,
			}
	return {
		"current_tier": "Legendary",
		"next_tier": "Legendary",
		"remaining_rp": 0,
		"ratio": 1.0,
		"is_max": true,
	}


func season_remaining_text() -> String:
	var raw: String = season_ends_at.strip_edges()
	if raw == "":
		return ""
	var clean_iso: String = raw
	if clean_iso.ends_with("Z"):
		clean_iso = clean_iso.substr(0, clean_iso.length() - 1)
	var end_unix: int = int(Time.get_unix_time_from_datetime_string(clean_iso))
	if end_unix <= 0:
		return ""
	var now_unix: int = int(Time.get_unix_time_from_system())
	var diff: int = end_unix - now_unix
	if diff <= 0:
		return "Season berakhir"
	var days: int = int(diff / 86400)
	var hours: int = int((diff % 86400) / 3600)
	var mins: int = int((diff % 3600) / 60)
	if days > 0:
		return "Sisa %d hari %d jam" % [days, hours]
	if hours > 0:
		return "Sisa %d jam %d menit" % [hours, mins]
	return "Sisa %d menit" % maxi(1, mins)

func claimable_missions_count() -> int:
	var cnt: int = 0
	for m in daily_missions:
		if m is Dictionary:
			var d: Dictionary = m as Dictionary
			if int(d.get("claimed", 0)) == 0 and int(d.get("progress", 0)) >= maxi(1, int(d.get("target", 1))):
				cnt += 1
	return cnt

func get_player_level() -> int:
	return _compute_level(local_xp)

func add_vp(delta: int) -> void:
	if delta <= 0:
		return
	vp_total += delta
	_save_local()
	shop_loaded.emit(true, {"vp_total": vp_total, "owned": owned_cosmetics, "loadout": equipped_cosmetics, "catalog": shop_catalog})

func _ensure_default_owned() -> void:
	for fid in BuddyCosmetics.default_owned():
		if not owned_cosmetics.has(fid):
			owned_cosmetics.append(fid)
	equipped_cosmetics = BuddyCosmetics.sanitize_loadout(equipped_cosmetics)

func is_cosmetic_owned(item_id: String) -> bool:
	_ensure_default_owned()
	return owned_cosmetics.has(item_id)

func get_equipped_cosmetics() -> Dictionary:
	_ensure_default_owned()
	return equipped_cosmetics.duplicate(true)

func fetch_shop() -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	_ensure_default_owned()
	if _http_shop == null:
		_sync_shop_done = true
		shop_loaded.emit(false, {"vp_total": vp_total, "owned": owned_cosmetics, "loadout": equipped_cosmetics, "catalog": shop_catalog})
		return
	_http_shop.cancel_request()
	var s_url: String = "%s/api/shop?player_id=%s" % [base_url, player_id.uri_encode()]
	var err: int = _http_shop.request(s_url, _auth_headers())
	if err != OK:
		_sync_shop_done = true
		shop_loaded.emit(false, {"vp_total": vp_total, "owned": owned_cosmetics, "loadout": equipped_cosmetics, "catalog": shop_catalog})

func _on_shop_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_sync_shop_done = true
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		shop_loaded.emit(false, {"vp_total": vp_total, "owned": owned_cosmetics, "loadout": equipped_cosmetics, "catalog": shop_catalog})
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		_sync_shop_ok = true
		last_server_sync_unix = int(Time.get_unix_time_from_system())
		if d.has("vp_total"):
			vp_total = maxi(0, int(d["vp_total"]))
		if d.has("catalog") and d["catalog"] is Array:
			shop_catalog = d["catalog"]
		if d.has("owned") and d["owned"] is Array:
			for oid in (d["owned"] as Array):
				var s_oid: String = String(oid).strip_edges()
				if s_oid != "" and not owned_cosmetics.has(s_oid):
					owned_cosmetics.append(s_oid)
		_ensure_default_owned()
		if d.has("loadout") and d["loadout"] is Dictionary:
			equipped_cosmetics = BuddyCosmetics.sanitize_loadout(d["loadout"])
		_save_local()
		cosmetics_changed.emit(get_equipped_cosmetics())
		shop_loaded.emit(true, d)
	else:
		shop_loaded.emit(false, {"vp_total": vp_total, "owned": owned_cosmetics, "loadout": equipped_cosmetics, "catalog": shop_catalog})

func _get_offline_item_cost(clean_id: String) -> int:
	if clean_id.begins_with("rc_"):
		return RacingCatalog.get_item_cost_vp(clean_id)
	if clean_id.begins_with("cb_"):
		return BallCatalog.get_item_cost_vp(clean_id)
	if clean_id.begins_with("dlc_"):
		var dlc_node: Node = get_node_or_null("/root/DlcManager")
		if dlc_node != null and dlc_node.has_method("get_package"):
			var pkg: Dictionary = dlc_node.call("get_package", clean_id.substr(4)) as Dictionary
			if not pkg.is_empty():
				return maxi(0, int(pkg.get("cost_vp", 0)))
		return -1
	for c in shop_catalog:
		if c is Dictionary and String((c as Dictionary).get("item_id", "")) == clean_id:
			return maxi(0, int((c as Dictionary).get("cost_vp", 0)))
	var info: Dictionary = BuddyCosmetics.get_item(clean_id)
	if not info.is_empty():
		return maxi(0, int(info.get("cost_vp", 0)))
	return -1

func _buy_item_offline(clean_id: String) -> void:
	_ensure_default_owned()
	if is_cosmetic_owned(clean_id):
		item_purchased.emit(true, clean_id, "Sudah dimiliki!")
		return
	var cost: int = _get_offline_item_cost(clean_id)
	if cost < 0:
		item_purchased.emit(false, clean_id, "Item tidak ditemukan secara offline")
		return
	if vp_total < cost:
		item_purchased.emit(false, clean_id, "Saldo VP belum cukup (punya %d VP, butuh %d VP)" % [vp_total, cost])
		return
	vp_total -= cost
	owned_cosmetics.append(clean_id)
	if not clean_id.begins_with("dlc_") and not clean_id.begins_with("rc_"):
		var info: Dictionary = BuddyCosmetics.get_item(clean_id)
		if not info.is_empty():
			var sl: String = String(info.get("slot", ""))
			if sl != "":
				equipped_cosmetics[sl] = clean_id
	_save_local()
	if clean_id.begins_with("dlc_") or clean_id.begins_with("rc_"):
		var dlc_node: Node = get_node_or_null("/root/DlcManager")
		if dlc_node != null and dlc_node.has_method("notify_unlock_changed"):
			dlc_node.call("notify_unlock_changed")
	cosmetics_changed.emit(get_equipped_cosmetics())
	item_purchased.emit(true, clean_id, "Berhasil dibeli (offline)!")

func buy_cosmetic(item_id: String) -> void:
	_ensure_http_nodes()
	_ensure_player_id()
	_ensure_default_owned()
	var clean_id: String = item_id.strip_edges()
	if clean_id == "":
		item_purchased.emit(false, clean_id, "Item tidak valid")
		return
	if _http_shop_act == null:
		_buy_item_offline(clean_id)
		return
	_http_shop_act.cancel_request()
	_pending_shop_action = {"action": "buy", "item_id": clean_id}
	var headers := _json_headers()
	var body_str: String = JSON.stringify({
		"action": "buy",
		"player_id": player_id,
		"item_id": clean_id,
		"auto_equip": true,
	})
	var err: int = _http_shop_act.request(base_url + "/api/shop", headers, HTTPClient.METHOD_POST, body_str)
	if err != OK:
		_pending_shop_action = {}
		_buy_item_offline(clean_id)

func equip_cosmetic(slot: String, item_id: String) -> bool:
	_ensure_default_owned()
	var clean_slot: String = slot.strip_edges().to_lower()
	var clean_id: String = item_id.strip_edges()
	var info: Dictionary = BuddyCosmetics.get_item(clean_id)
	if info.is_empty() or String(info["slot"]) != clean_slot:
		return false
	if not is_cosmetic_owned(clean_id):
		return false
	equipped_cosmetics[clean_slot] = clean_id
	_save_local()
	cosmetics_changed.emit(get_equipped_cosmetics())

	_ensure_http_nodes()
	_ensure_player_id()
	if _http_shop_act != null:
		_http_shop_act.cancel_request()
		_pending_shop_action = {"action": "equip", "slot": clean_slot, "item_id": clean_id}
		var headers := _json_headers()
		var body_str: String = JSON.stringify({
			"action": "equip",
			"player_id": player_id,
			"slot": clean_slot,
			"item_id": clean_id,
		})
		_http_shop_act.request(base_url + "/api/shop", headers, HTTPClient.METHOD_POST, body_str)
	return true

func _on_shop_act_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var act_info: Dictionary = _pending_shop_action.duplicate(true)
	_pending_shop_action = {}
	var act: String = String(act_info.get("action", "buy"))
	var target_id: String = String(act_info.get("item_id", ""))
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		if act == "buy" and (result != HTTPRequest.RESULT_SUCCESS or code == 0 or code >= 500 or (code == 404 and (target_id.begins_with("dlc_") or target_id.begins_with("rc_")))):
			_buy_item_offline(target_id)
			return
		var err_msg: String = "Transaksi gagal (HTTP %d)" % code
		if parsed is Dictionary and String((parsed as Dictionary).get("error", "")) != "":
			err_msg = String((parsed as Dictionary)["error"])
		if act == "buy":
			item_purchased.emit(false, target_id, err_msg)
		return
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		if d.has("vp_total"):
			vp_total = maxi(0, int(d["vp_total"]))
		if d.has("owned") and d["owned"] is Array:
			for oid in (d["owned"] as Array):
				var s_oid: String = String(oid).strip_edges()
				if s_oid != "" and not owned_cosmetics.has(s_oid):
					owned_cosmetics.append(s_oid)
		_ensure_default_owned()
		if d.has("loadout") and d["loadout"] is Dictionary:
			equipped_cosmetics = BuddyCosmetics.sanitize_loadout(d["loadout"])
		_save_local()
		cosmetics_changed.emit(get_equipped_cosmetics())
		if act == "buy":
			var bought_id: String = String(d.get("bought_item", target_id))
			var msg: String = "Sudah dimiliki & langsung dipasang!" if bool(d.get("already_owned", false)) else "Berhasil dibeli & dipasang!"
			item_purchased.emit(true, bought_id, msg)

func _save_local() -> void:
	_ensure_default_owned()
	var data: Dictionary = {
		"base_url": base_url,
		"player_id": player_id,
		"nickname": nickname,
		"avatar_color": avatar_color,
		"avatar_id": avatar_id,
		"frame_id": frame_id,
		"local_xp": local_xp,
		"local_wins": local_wins,
		"local_matches": local_matches,
		"total_kills": total_kills,
		"total_deaths": total_deaths,
		"rank_points": rank_points,
		"tier": tier,
		"active_season": active_season,
		"active_season_title": active_season_title,
		"season_ends_at": season_ends_at,
		"last_server_sync_unix": last_server_sync_unix,
		"vp_total": vp_total,
		"streak": streak,
		"best_streak": best_streak,
		"pending_queue": pending_queue,
		"match_history_local": match_history_local,
		"rivals_local": rivals_local,
		"daily_missions": daily_missions,
		"day_key_wib": day_key_wib,
		"cached_leaderboard": cached_leaderboard,
		"ai_accounts": ai_accounts,
		"owned_cosmetics": owned_cosmetics,
		"equipped_cosmetics": equipped_cosmetics,
		"shop_catalog": shop_catalog,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _load_local() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_ensure_default_owned()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		_ensure_default_owned()
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		_ensure_default_owned()
		return
	var d: Dictionary = parsed as Dictionary
	var saved_url: String = String(d.get("base_url", "")).strip_edges()
	if saved_url != "" and not saved_url.contains("thecuptip-ranking.vercel.app"):
		base_url = saved_url
	player_id = String(d.get("player_id", ""))
	nickname = String(d.get("nickname", "Cup Buddy"))
	avatar_color = int(d.get("avatar_color", 0))
	avatar_id = String(d.get("avatar_id", "av_01"))
	frame_id = String(d.get("frame_id", "cyan"))
	local_xp = int(d.get("local_xp", 0))
	local_wins = int(d.get("local_wins", 0))
	local_matches = int(d.get("local_matches", 0))
	total_kills = int(d.get("total_kills", 0))
	total_deaths = int(d.get("total_deaths", 0))
	rank_points = int(d.get("rank_points", 100))
	tier = String(d.get("tier", "Rookie C"))
	active_season = String(d.get("active_season", "S1-2026"))
	active_season_title = String(d.get("active_season_title", ""))
	season_ends_at = String(d.get("season_ends_at", "2027-01-01T00:00:00Z"))
	last_server_sync_unix = int(d.get("last_server_sync_unix", 0))
	vp_total = int(d.get("vp_total", 0))
	streak = int(d.get("streak", 0))
	best_streak = int(d.get("best_streak", 0))
	if d.get("pending_queue") is Array:
		pending_queue = d["pending_queue"]
	if d.get("match_history_local") is Array:
		match_history_local = d["match_history_local"]
	if d.get("rivals_local") is Dictionary:
		rivals_local = d["rivals_local"]
	if d.get("daily_missions") is Array:
		daily_missions = d["daily_missions"]
	day_key_wib = String(d.get("day_key_wib", ""))
	if d.get("cached_leaderboard") is Array:
		cached_leaderboard = d["cached_leaderboard"]
	if d.get("ai_accounts") is Array:
		ai_accounts = d["ai_accounts"]
	if d.get("owned_cosmetics") is Array:
		owned_cosmetics = d["owned_cosmetics"]
	if d.get("equipped_cosmetics") is Dictionary:
		equipped_cosmetics = BuddyCosmetics.sanitize_loadout(d["equipped_cosmetics"])
	if d.get("shop_catalog") is Array:
		shop_catalog = d["shop_catalog"]
	_ensure_default_owned()
	_ensure_ai_accounts()
