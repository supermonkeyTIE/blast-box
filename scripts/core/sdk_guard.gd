class_name SdkGuard
extends Node
## The only place that talks to the CrazyGames SDK. Every call is a no-op unless we run on
## the web with an initialised SDK, so desktop and non-CrazyGames hosts never error.

const AD_MIN_INTERVAL_MSEC: int = 180_000
const AD_MIN_RUNS: int = 3
const AD_START_TIMEOUT_MSEC: int = 4_000
const AD_TOTAL_TIMEOUT_MSEC: int = 90_000

var _sdk: Node
var _bridge: Node
var _want_playing: bool = false
var _sent_playing: bool = false
var _runs_since_ad: int = 0
var _last_ad_msec: int = 0
var _ad_started: bool = false
var _ad_done: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sdk = get_node_or_null("/root/CrazyGames")
	_bridge = get_node_or_null("/root/CrazyGamesBridge")
	if OS.has_feature("web") and _sdk != null and _bridge != null:
		# Deferred so the addon flags itself initialised before we flush our state.
		_bridge.callbacks.sdk_initialized.connect(_sync, CONNECT_DEFERRED)
		_bridge.callbacks.ad_status_change.connect(_on_ad_status)


func is_available() -> bool:
	return OS.has_feature("web") and _sdk != null and _bridge != null and _sdk.is_initialised


func gameplay_start() -> void:
	_want_playing = true
	_sync()


func gameplay_stop() -> void:
	if _want_playing:
		_runs_since_ad += 1
	_want_playing = false
	_sync()


func happy_time() -> void:
	if is_available():
		_sdk.Game.happy_time()


## Call between rounds. Returns immediately unless an ad is due.
## Talks to the bridge directly: the addon's request_ad_async() never returns after an ad
## error, because it reports errors with state "started".
func maybe_midgame_ad() -> void:
	var now: int = Time.get_ticks_msec()
	if not is_available() or _runs_since_ad < AD_MIN_RUNS or now - _last_ad_msec < AD_MIN_INTERVAL_MSEC:
		return
	_runs_since_ad = 0
	_last_ad_msec = now
	_ad_started = false
	_ad_done = false
	get_tree().paused = true
	_bridge.request_ad("midgame")
	while not _ad_done:
		await get_tree().process_frame
		var waited: int = Time.get_ticks_msec() - now
		if waited > AD_TOTAL_TIMEOUT_MSEC or (not _ad_started and waited > AD_START_TIMEOUT_MSEC):
			break
	get_tree().paused = false


func _sync() -> void:
	if not is_available() or _want_playing == _sent_playing:
		return
	_sent_playing = _want_playing
	if _want_playing:
		_sdk.Game.gameplay_start()
	else:
		_sdk.Game.gameplay_stop()


func _on_ad_status(status: Dictionary) -> void:
	if status.has("error") or status.get("state", "") == "finished":
		_ad_done = true
	else:
		_ad_started = true
