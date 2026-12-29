class_name Sfx
extends Node
## Plays the synthesized clips (tools/audio/build_sfx.js) through a small voice pool.

const VOICES: int = 12
const COMBO_WINDOW_MSEC: int = 650
const COMBO_STEPS: int = 14
const CLIPS: Dictionary[StringName, AudioStream] = {
	&"blast_foundry": preload("res://assets/audio/blast_foundry.wav"),
	&"blast_confetti": preload("res://assets/audio/blast_confetti.wav"),
	&"blast_plasma": preload("res://assets/audio/blast_plasma.wav"),
	&"blast_popcorn": preload("res://assets/audio/blast_popcorn.wav"),
	&"blast_slime": preload("res://assets/audio/blast_slime.wav"),
	&"blast_bubble": preload("res://assets/audio/blast_bubble.wav"),
	&"blast_lightning": preload("res://assets/audio/blast_lightning.wav"),
	&"blast_star": preload("res://assets/audio/blast_star.wav"),
	&"bubbles": preload("res://assets/audio/bubbles.wav"),
	&"gust": preload("res://assets/audio/gust.wav"),
	&"thunder": preload("res://assets/audio/thunder.wav"),
	&"amb_sky": preload("res://assets/audio/amb_sky.wav"),
	&"amb_deep": preload("res://assets/audio/amb_deep.wav"),
	&"slow_in": preload("res://assets/audio/slow_in.wav"),
	&"slow_out": preload("res://assets/audio/slow_out.wav"),
	&"bumper": preload("res://assets/audio/bumper.wav"),
	&"crate": preload("res://assets/audio/crate.wav"),
	&"fan": preload("res://assets/audio/fan.wav"),
	&"coin": preload("res://assets/audio/coin.wav"),
	&"reload": preload("res://assets/audio/reload.wav"),
	&"dry": preload("res://assets/audio/dry.wav"),
	&"land": preload("res://assets/audio/land.wav"),
	&"click": preload("res://assets/audio/click.wav"),
	&"denied": preload("res://assets/audio/denied.wav"),
	&"purchase": preload("res://assets/audio/purchase.wav"),
	&"record": preload("res://assets/audio/record.wav"),
	&"sizzle": preload("res://assets/audio/sizzle.wav"),
	&"thruster": preload("res://assets/audio/thruster.wav"),
	&"pw_rocket": preload("res://assets/audio/pw_rocket.wav"),
	&"pw_shield": preload("res://assets/audio/pw_shield.wav"),
	&"pw_frenzy": preload("res://assets/audio/pw_frenzy.wav"),
	&"pw_surge": preload("res://assets/audio/pw_surge.wav"),
	&"pw_end": preload("res://assets/audio/pw_end.wav"),
	&"shield_pop": preload("res://assets/audio/shield_pop.wav"),
	&"ice_smash": preload("res://assets/audio/ice_smash.wav"),
	&"updraft": preload("res://assets/audio/updraft.wav"),
}

## Interface sounds keep their pitch on every map.
const INTERFACE: Array[StringName] = [&"click", &"denied", &"purchase", &"record",
		&"pw_rocket", &"pw_shield", &"pw_frenzy", &"pw_surge", &"pw_end"]
const AMBIENCE_DB: float = -17.0

var played: int = 0
## Current map's tint for everything in the world. Bus filters do not reach web audio samples,
## so maps change pitch and layer clips instead.
var world_pitch: float = 1.0
var world_layer: StringName = &""

var _voices: Array[AudioStreamPlayer] = []
var _ambience: AudioStreamPlayer = AudioStreamPlayer.new()
var _next: int = 0
var _combo: int = 0
var _last_coin_msec: int = -10_000
var _mutes: Dictionary[StringName, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in VOICES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_ambience.volume_db = AMBIENCE_DB
	add_child(_ambience)


func _exit_tree() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		voice.stream = null
	_ambience.stop()
	_ambience.stream = null
	AudioServer.set_bus_mute(0, false)


func set_map(map: MapDef) -> void:
	world_pitch = map.pitch
	world_layer = map.layer
	var wanted: AudioStream = CLIPS.get(map.ambience, null)
	if _ambience.stream != wanted:
		_ambience.stop()
		_ambience.stream = wanted
		if wanted != null:
			_ambience.play()


## Blasts, bounces and landings: adds the map's extra layer, e.g. bubbles underwater.
func play_impact(clip: StringName, volume_db: float = 0.0) -> void:
	play(clip, 1.0, volume_db)
	if world_layer != &"":
		play(world_layer, 1.0 / world_pitch, volume_db - 5.0, 0.18)


func play(clip: StringName, pitch: float = 1.0, volume_db: float = 0.0, jitter: float = 0.06) -> void:
	if clip not in INTERFACE:
		pitch *= world_pitch
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = CLIPS[clip]
	voice.pitch_scale = maxf(pitch * randf_range(1.0 - jitter, 1.0 + jitter), 0.05)
	voice.volume_db = volume_db
	voice.play()
	played += 1


## Rapid pickups climb a major pentatonic scale.
func play_coin() -> void:
	var now: int = Time.get_ticks_msec()
	_combo = mini(_combo + 1, COMBO_STEPS) if now - _last_coin_msec < COMBO_WINDOW_MSEC else 0
	_last_coin_msec = now
	play(&"coin", coin_pitch(_combo), -5.0, 0.0)


static func coin_pitch(step: int) -> float:
	const SCALE: Array[int] = [0, 2, 4, 7, 9]
	return pow(2.0, (SCALE[step % 5] + 12 * floori(step / 5.0)) / 12.0) * 0.8


## Several reasons can mute at once (player, ad, portal); sound returns when all clear.
func set_mute(reason: StringName, active: bool) -> void:
	_mutes[reason] = active
	AudioServer.set_bus_mute(0, _mutes.values().has(true))
