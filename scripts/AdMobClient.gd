extends Node
# AdMobClient.gd — Autoload jembatan Google AdMob (Android) untuk The Cup Tip.
# - Default menggunakan Google Official Test Ad Unit IDs (100% aman dari invalid traffic saat testing).
# - Saat build produksi di CI, ID asli disuntik otomatis dari GitHub Secrets:
#   ADMOB_APP_ID, ADMOB_REWARDED_ID, ADMOB_INTERSTITIAL_ID.
# - Di Web / Desktop / saat AdMob belum siap, fallback mulus ke SponsorAdModal mandiri.

signal reward_earned(coins: int)
signal reward_closed
signal interstitial_closed

const TEST_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"
const TEST_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const INTERSTITIAL_COOLDOWN_SEC: float = 180.0
const DEFAULT_REWARD_VP: int = 250

var _plugin: Object = null
var _ready_ok: bool = false
var _last_interstitial_t: float = -999.0

func _ready() -> void:
	if Engine.has_singleton("CupTipAdMob"):
		_plugin = Engine.get_singleton("CupTipAdMob")
		if _plugin != null:
			_plugin.connect("admob_initialized", Callable(self, "_on_initialized"))
			_plugin.connect("rewarded_earned", Callable(self, "_on_rewarded_earned"))
			_plugin.connect("rewarded_closed", Callable(self, "_on_rewarded_closed"))
			_plugin.connect("interstitial_closed", Callable(self, "_on_interstitial_closed"))
			_plugin.call("initialize")

func _rewarded_unit_id() -> String:
	var v: String = String(ProjectSettings.get_setting("thecuptip/admob/rewarded_id", "")).strip_edges()
	return v if v != "" else TEST_REWARDED_ID

func _interstitial_unit_id() -> String:
	var v: String = String(ProjectSettings.get_setting("thecuptip/admob/interstitial_id", "")).strip_edges()
	return v if v != "" else TEST_INTERSTITIAL_ID

func _on_initialized() -> void:
	_ready_ok = true
	preload_ads()

func preload_ads() -> void:
	if _plugin == null:
		return
	_plugin.call("loadRewarded", _rewarded_unit_id())
	_plugin.call("loadInterstitial", _interstitial_unit_id())

func is_available() -> bool:
	return _plugin != null and _ready_ok

func is_rewarded_ready() -> bool:
	if _plugin == null:
		return false
	return bool(_plugin.call("isRewardedReady"))

func show_rewarded() -> bool:
	if not is_rewarded_ready():
		if _plugin != null:
			_plugin.call("loadRewarded", _rewarded_unit_id())
		return false
	return bool(_plugin.call("showRewarded"))

func maybe_show_interstitial() -> bool:
	if _plugin == null:
		return false
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_interstitial_t < INTERSTITIAL_COOLDOWN_SEC:
		return false
	if not bool(_plugin.call("isInterstitialReady")):
		_plugin.call("loadInterstitial", _interstitial_unit_id())
		return false
	_last_interstitial_t = now
	return bool(_plugin.call("showInterstitial"))

func _on_rewarded_earned(amount: int, _rtype: String) -> void:
	var rw: int = amount if amount > 0 else DEFAULT_REWARD_VP
	reward_earned.emit(rw)

func _on_rewarded_closed() -> void:
	reward_closed.emit()
	if _plugin != null:
		_plugin.call("loadRewarded", _rewarded_unit_id())

func _on_interstitial_closed() -> void:
	interstitial_closed.emit()
	if _plugin != null:
		_plugin.call("loadInterstitial", _interstitial_unit_id())
