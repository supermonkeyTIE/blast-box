class_name Hud
extends CanvasLayer
## In-run readouts, the first-blast hint and the first-run tutorial prompts.

var _shown_height: int = -1
var _shown_coins: int = -1
var power: PowerHud = PowerHud.new()
var _prompt: TutorialPrompt = TutorialPrompt.new()

@onready var _run: Control = $Run
@onready var _height: Label = $Run/Height
@onready var _best: Label = $Run/Best
@onready var _coins: Label = $Run/CoinBox/Row/Coins
@onready var _hint: Label = $Run/Hint
@onready var _slow_tint: ColorRect = $SlowTint


func _ready() -> void:
	_run.add_child(power)
	_run.add_child(_prompt)
	get_window().size_changed.connect(_fit_orientation)
	_fit_orientation()


func show_run(best: int) -> void:
	_run.visible = true
	_hint.visible = true
	power.dismiss()
	_prompt.dismiss()
	_best.text = "BEST %d M" % best if best > 0 else ""
	set_height(0)
	set_coins(0)


func hide_run() -> void:
	_run.visible = false
	power.dismiss()
	_prompt.dismiss()
	set_slow(0.0)


func hide_hint() -> void:
	_hint.visible = false


## Replaces the static hint while the tutorial is talking.
func show_prompt(text: String) -> void:
	hide_hint()
	_prompt.present(text)


func fade_prompt() -> void:
	_prompt.fade_out()


func set_height(metres: int) -> void:
	if metres != _shown_height:
		_shown_height = metres
		_height.text = "%d M" % metres


func set_coins(amount: int) -> void:
	if amount != _shown_coins:
		_shown_coins = amount
		_coins.text = str(amount)


func set_slow(amount: float) -> void:
	_slow_tint.color.a = amount * 0.13


## Flips the design resolution in portrait so text stays readable on phones.
func _fit_orientation() -> void:
	var window: Window = get_window()
	var target: Vector2i = Vector2i(720, 1280) if window.size.x < window.size.y else Vector2i(1280, 720)
	if window.content_scale_size != target:
		window.content_scale_size = target
