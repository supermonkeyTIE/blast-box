class_name Tutorial
extends Node
## First-run coach: three prompts that advance as the player performs each action.
## Knows nothing of the HUD or the save; Game listens and wires those up.

signal step_changed(step: Step)
signal completed

enum Step { OFF, AIM, RELEASE, RELOAD }

const PROMPTS: Dictionary[Step, String] = {
	Step.AIM: "HOLD & AIM TO SLOW TIME",
	Step.RELEASE: "RELEASE TO BLAST OPPOSITE",
	Step.RELOAD: "LAND OR BREAK CRATES TO RELOAD",
}
## Real seconds the reload prompt stays up when the player never reloads.
const RELOAD_TIME: float = 3.5
## A blast into the floor reloads at once; keep the prompt up long enough to be read.
const RELOAD_MIN_TIME: float = 1.4

var step: Step = Step.OFF

var _elapsed: float = 0.0
var _reloaded: bool = false


func is_active() -> bool:
	return step != Step.OFF


## True until the first shot, while the player is still learning to aim.
func is_aiming_lesson() -> bool:
	return step == Step.AIM or step == Step.RELEASE


func begin() -> void:
	_elapsed = 0.0
	_reloaded = false
	_go(Step.AIM)


## Follows the finger both ways, so a cancelled touch returns to the first prompt.
func set_holding(holding: bool) -> void:
	if is_aiming_lesson():
		_go(Step.RELEASE if holding else Step.AIM)


func on_fired() -> void:
	if is_aiming_lesson():
		_go(Step.RELOAD)


func on_reloaded() -> void:
	if step == Step.RELOAD:
		_reloaded = true


## The run ended or was left. Having fired counts as done, otherwise it runs again next time.
func stop() -> void:
	if step == Step.RELOAD:
		_finish()
	else:
		_go(Step.OFF)


func _process(delta: float) -> void:
	if step != Step.RELOAD:
		return
	_elapsed += minf(TimeFx.real_delta(delta), 0.1)
	if _elapsed >= RELOAD_TIME or (_reloaded and _elapsed >= RELOAD_MIN_TIME):
		_finish()


func _finish() -> void:
	_go(Step.OFF)
	completed.emit()


func _go(next: Step) -> void:
	if next != step:
		step = next
		step_changed.emit(step)
