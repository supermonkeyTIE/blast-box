class_name Hud
extends CanvasLayer
## In-run readouts, first-blast hint and the game-over card.

signal retry_requested

## Stops the click that lost the run from instantly skipping the results.
const RETRY_LOCKOUT_MSEC: int = 350

var _shown_height: int = -1
var _shown_coins: int = -1
var _over_since: int = 0

@onready var _run: Control = $Run
@onready var _height: Label = $Run/Height
@onready var _best: Label = $Run/Best
@onready var _coins: Label = $Run/CoinBox/Row/Coins
@onready var _hint: Label = $Run/Hint
@onready var _slow_tint: ColorRect = $SlowTint
@onready var _over: Control = $Over
@onready var _card: PanelContainer = $Over/Center/Card
@onready var _title: Label = $Over/Center/Card/Rows/Title
@onready var _result: Label = $Over/Center/Card/Rows/Result
@onready var _details: Label = $Over/Center/Card/Rows/Details


func _ready() -> void:
	get_window().size_changed.connect(_fit_orientation)
	_fit_orientation()


func show_run(best: int) -> void:
	_over.visible = false
	_run.visible = true
	_hint.visible = true
	_best.text = "BEST %d M" % best if best > 0 else ""
	set_height(0)
	set_coins(0)


func hide_hint() -> void:
	_hint.visible = false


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


func show_game_over(height: int, best: int, coins: int, total: int, is_best: bool) -> void:
	_title.text = "NEW BEST!" if is_best else "MELTED!"
	_result.text = "%d M" % height
	_details.text = "BEST  %d M\nCOINS  +%d   (TOTAL %d)" % [best, coins, total]
	_run.visible = false
	_over.visible = true
	_over_since = Time.get_ticks_msec()
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2.ONE * 0.7
	var tween: Tween = create_tween()
	tween.tween_property(_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _input(event: InputEvent) -> void:
	if not _over.visible or Time.get_ticks_msec() - _over_since < RETRY_LOCKOUT_MSEC:
		return
	var key: InputEventKey = event as InputEventKey
	var click: InputEventMouseButton = event as InputEventMouseButton
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if (key != null and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER]) \
			or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT) \
			or (touch != null and touch.pressed):
		get_viewport().set_input_as_handled()
		retry_requested.emit()


## Flips the design resolution in portrait so text stays readable on phones.
func _fit_orientation() -> void:
	var window: Window = get_window()
	var target: Vector2i = Vector2i(720, 1280) if window.size.x < window.size.y else Vector2i(1280, 720)
	if window.content_scale_size != target:
		window.content_scale_size = target
