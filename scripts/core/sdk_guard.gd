class_name SdkGuard
extends Node
## The only place that talks to the CrazyGames SDK. Every call is a no-op unless we run on
## the web with an initialised SDK, so desktop and non-CrazyGames hosts never error.
## Desktop builds simulate rewarded ads so the whole loop can be playtested.

## The SDK finished loading: cloud data can be read now.
signal ready_for_data
## Mute the game while an ad is on screen.
signal ad_playing(active: bool)

const AD_MIN_INTERVAL_MSEC: int = 180_000
const AD_MIN_RUNS: int = 3
const AD_START_TIMEOUT_MSEC: int = 4_000
const REWARD_START_TIMEOUT_MSEC: int = 8_000
const AD_TOTAL_TIMEOUT_MSEC: int = 120_000
const CLOUD_KEY: String = "blast_box_save"

var _sdk: Node
var _bridge: Node
var _want_playing: bool = false
var _sent_playing: bool = false
var _runs_since_ad: int = 0
var _last_ad_msec: int = 0
var _waiting: bool = false
var _ad_started: bool = false
var _ad_done: bool = false
var _ad_failed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sdk = get_node_or_null("/root/CrazyGames")
	_bridge = get_node_or_null("/root/CrazyGamesBridge")
	if OS.has_feature("web") and _sdk != null and _bridge != null:
		# Deferred so the addon flags itself initialised before we flush our state.
		_bridge.callbacks.sdk_initialized.connect(_on_initialized, CONNECT_DEFERRED)
		_bridge.callbacks.ad_status_change.connect(_on_ad_status)


func is_available() -> bool:
	return OS.has_feature("web") and _sdk != null and _bridge != null and _sdk.is_initialised


## Whether reward buttons should be shown at all.
func can_reward() -> bool:
	return is_available() or not OS.has_feature("web")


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


## Portal-level mute requested by CrazyGames.
func platform_muted() -> bool:
	return is_available() and bool(_sdk.Game.get_game_settings().get("muteAudio", false))


func cloud_load() -> String:
	if not is_available():
		return ""
	var value: Variant = _sdk.Data.data_get_item(CLOUD_KEY)
	return value if value is String else ""


func cloud_save(json: String) -> void:
	# The addon pastes the value into a quoted JS string, so refuse anything that could break out.
	if is_available() and not json.contains("'") and not json.contains("\\"):
		_sdk.Data.data_set_item(CLOUD_KEY, json)


## Call between rounds. Returns immediately unless an ad is due.
func maybe_midgame_ad() -> void:
	if not is_available() or _runs_since_ad < AD_MIN_RUNS \
			or Time.get_ticks_msec() - _last_ad_msec < AD_MIN_INTERVAL_MSEC:
		return
	await _show_ad("midgame", AD_START_TIMEOUT_MSEC)


## Returns true only when the player earned the reward.
func rewarded_ad() -> bool:
	if not OS.has_feature("web"):
		await get_tree().create_timer(0.2, true, false, true).timeout
		return true
	if not is_available():
		return false
	return await _show_ad("rewarded", REWARD_START_TIMEOUT_MSEC)


## Talks to the bridge directly: the addon's request_ad_async() never returns after an ad
## error, because it reports errors with state "started".
func _show_ad(type: String, start_timeout: int) -> bool:
	if _waiting:
		return false
	var began: int = Time.get_ticks_msec()
	_runs_since_ad = 0
	_last_ad_msec = began
	_waiting = true
	_ad_started = false
	_ad_done = false
	_ad_failed = false
	get_tree().paused = true
	ad_playing.emit(true)
	_bridge.request_ad(type)
	while not _ad_done:
		await get_tree().process_frame
		var waited: int = Time.get_ticks_msec() - began
		if waited > AD_TOTAL_TIMEOUT_MSEC or (not _ad_started and waited > start_timeout):
			break
	_waiting = false
	get_tree().paused = false
	ad_playing.emit(false)
	return _ad_done and not _ad_failed


func _sync() -> void:
	if not is_available() or _want_playing == _sent_playing:
		return
	_sent_playing = _want_playing
	if _want_playing:
		_sdk.Game.gameplay_start()
	else:
		_sdk.Game.gameplay_stop()


func _on_initialized() -> void:
	_sync()
	ready_for_data.emit()


func _on_ad_status(status: Dictionary) -> void:
	var failed: bool = status.has("error")
	var over: bool = failed or status.get("state", "") == "finished"
	if not _waiting:
		# An ad that starts after we gave up waiting still has to freeze the game.
		get_tree().paused = not over
		ad_playing.emit(not over)
	elif over:
		_ad_failed = failed
		_ad_done = true
	else:
		_ad_started = true
