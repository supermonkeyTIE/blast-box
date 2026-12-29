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
}

var played: int = 0

var _voices: Array[AudioStreamPlayer] = []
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


func _exit_tree() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		voice.stream = null
	AudioServer.set_bus_mute(0, false)


func play(clip: StringName, pitch: float = 1.0, volume_db: float = 0.0, jitter: float = 0.06) -> void:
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
