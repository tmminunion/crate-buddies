extends RefCounted
# MatchStats.gd — pengumpul statistik satu pertandingan (dasar untuk LP / VP / misi harian di server).
# Hanya MENCATAT; tidak mengubah logika gameplay. Dimiliki Main (`Main.stats`), direset tiap pertandingan baru.
# Lihat modes/RANKING_STATS_PLAN.md (M1..M9).

const KINDS: Array = [
	"kills",            # kill oleh unit yang dikendalikan pemain lokal (M2)
	"team_kills",       # kill oleh tim pemain (termasuk AI sekutu)
	"deaths",           # kematian unit pemain lokal
	"assists",          # (M2)
	"damage",           # damage ke musuh oleh pemain lokal (M2)
	"bases_destroyed",  # markas lawan yang dihancurkan tim pemain
	"boss_kills",       # boss netral/raid yang dikalahkan tim pemain
	"objectives",       # bendera / zona / payload / gol / bom — khas mode (M4/M5)
]

var mode: String = "tdm"
var map_id: String = "island"
var difficulty: String = "normal"
var _started_ms: int = 0
var _counts: Dictionary = {}
var extra: Dictionary = {}    # statistik khas mode (placement, wave, lap_best, ...)
var _unit_scores: Dictionary = {}   # instance id unit tim pemain -> skor MVP (kill×3, assist×1, damage/100)
var _human_uid: int = 0
const MVP_WEIGHTS: Dictionary = {"kills": 3.0, "assists": 1.0, "damage": 0.01}

func begin(p_mode: String, p_map: String, p_diff: String) -> void:
	mode = p_mode
	map_id = p_map
	difficulty = p_diff
	_started_ms = Time.get_ticks_msec()
	_counts.clear()
	extra.clear()
	_unit_scores.clear()
	_human_uid = 0
	for k in KINDS:
		_counts[k] = 0

func add(kind: String, n: int = 1) -> void:
	_counts[kind] = int(_counts.get(kind, 0)) + n

# Skor MVP per unit tim pemain (termasuk AI sekutu) agar MVP = tertinggi di timnya
func credit_unit(uid: int, kind: String, n: float, is_human: bool) -> void:
	_unit_scores[uid] = float(_unit_scores.get(uid, 0.0)) + n * float(MVP_WEIGHTS.get(kind, 0.0))
	if is_human:
		_human_uid = uid

func human_score() -> float:
	if _human_uid == 0:
		return 0.0
	return float(_unit_scores.get(_human_uid, 0.0)) + float(get_count("bases_destroyed")) * 10.0 - float(get_count("deaths"))

# MVP bila skor pemain lokal tertinggi di antara unit timnya dan > 0
func is_mvp() -> bool:
	var hs: float = human_score()
	if _human_uid == 0 or hs <= 0.0:
		return false
	for uid in _unit_scores.keys():
		if int(uid) != _human_uid and float(_unit_scores[uid]) > hs:
			return false
	return true

func get_count(kind: String) -> int:
	return int(_counts.get(kind, 0))

# Dipanggil controller mode tepat sebelum _finish_match: tujuan (objektif) tim pemain + statistik khas mode
func mode_result(objectives_n: int, extras: Dictionary) -> void:
	add("objectives", maxi(0, objectives_n))
	for k in extras.keys():
		extra[String(k)] = extras[k]

# Pintu laporan untuk mode mandiri (BR, Survival, Racing, Cup Ball): catat hasil ke ranking sekali & kembalikan teks hadiah
static func report(mode_node: Node, won: bool, objectives_n: int, extras: Dictionary, kills_n: int = 0) -> String:
	var main: Node = mode_node.get_tree().current_scene if mode_node != null and mode_node.is_inside_tree() else null
	if main == null or not main.has_method("report_mode_finish"):
		return ""
	var info: Dictionary = main.report_mode_finish(won, objectives_n, extras, kills_n)
	return format_reward(info)

static func format_reward(info: Dictionary) -> String:
	if info.is_empty():
		return ""
	var rp: int = int(info.get("rp_delta", 0))
	var parts: Array = ["+%d XP" % int(info.get("xp_delta", 0)), ("+%d LP" if rp >= 0 else "%d LP") % rp, "+%d VP" % int(info.get("vp_delta", 0))]
	var txt: String = "  ·  ".join(parts)
	if int(info.get("streak", 0)) >= 2:
		txt += "  ·  🔥 x%d" % int(info.get("streak", 0))
	if bool(info.get("mvp", false)):
		txt += "  ·  ⭐ MVP"
	if bool(info.get("tier_up", false)):
		txt += "  ·  ⬆ %s" % String(info.get("tier", "")).to_upper()
	return txt

func set_extra(key: String, value: Variant) -> void:
	extra[key] = value

func duration_s() -> int:
	if _started_ms <= 0:
		return 0
	return maxi(0, int(round(float(Time.get_ticks_msec() - _started_ms) / 1000.0)))

# Kamus siap dilebur ke laporan RankingClient.record_match_result()
func snapshot() -> Dictionary:
	var ex: Dictionary = extra.duplicate(true)
	var placement_val: int = maxi(0, int(ex.get("placement", ex.get("wave", 0))))
	var d: Dictionary = {
		"mode": mode,
		"map_id": map_id,
		"difficulty": difficulty,
		"duration_s": duration_s(),
		"placement": placement_val,
		"extra": ex,
		"mvp": is_mvp(),
		"mvp_score": snappedf(human_score(), 0.1),
	}
	for k in KINDS:
		d[k] = int(_counts.get(k, 0))
	return d
