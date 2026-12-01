extends RefCounted
# MatchStats.gd — pengumpul statistik satu pertandingan (dasar untuk RP / VP / misi harian di server).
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

func begin(p_mode: String, p_map: String, p_diff: String) -> void:
	mode = p_mode
	map_id = p_map
	difficulty = p_diff
	_started_ms = Time.get_ticks_msec()
	_counts.clear()
	extra.clear()
	for k in KINDS:
		_counts[k] = 0

func add(kind: String, n: int = 1) -> void:
	_counts[kind] = int(_counts.get(kind, 0)) + n

func get_count(kind: String) -> int:
	return int(_counts.get(kind, 0))

func set_extra(key: String, value: Variant) -> void:
	extra[key] = value

func duration_s() -> int:
	if _started_ms <= 0:
		return 0
	return maxi(0, int(round(float(Time.get_ticks_msec() - _started_ms) / 1000.0)))

# Kamus siap dilebur ke laporan RankingClient.record_match_result()
func snapshot() -> Dictionary:
	var d: Dictionary = {
		"mode": mode,
		"map_id": map_id,
		"difficulty": difficulty,
		"duration_s": duration_s(),
		"extra": extra.duplicate(true),
	}
	for k in KINDS:
		d[k] = int(_counts.get(k, 0))
	return d
