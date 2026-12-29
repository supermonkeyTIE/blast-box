class_name TutorialPrompt
extends PanelContainer
## Floating top-centre banner. Never takes input, and wraps instead of overflowing.

const TOP: float = 148.0
const SIDE_MARGIN: float = 24.0
const FADE_TIME: float = 0.45

var _text: String = ""
var _label: Label
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiKit.framed(UiKit.PANEL, UiKit.YELLOW, 20, 12))
	_label = UiKit.label("", 38, Color.WHITE, true)
	add_child(_label)
	visible = false
	(get_parent() as Control).resized.connect(_layout)


func present(text: String) -> void:
	_restart_tween()
	_text = text
	visible = true
	modulate.a = 1.0
	_layout()
	scale = Vector2.ONE * 0.9
	_tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func fade_out() -> void:
	if not visible:
		return
	_restart_tween()
	_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_tween.tween_callback(hide)


func dismiss() -> void:
	if _tween != null:
		_tween.kill()
	visible = false


## Slow-mo must not stretch the animations.
func _restart_tween() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale(true)


func _layout() -> void:
	if not visible:
		return
	var area: Vector2 = (get_parent() as Control).size
	var portrait: bool = area.x < area.y
	var font_size: int = 46 if portrait else 38
	_label.label_settings.font_size = font_size
	# Wrapped by hand: an autowrapping label reports a huge height until it has been laid out once.
	var room: float = area.x - SIDE_MARGIN * 2.0 - get_theme_stylebox("panel").get_minimum_size().x
	var width: float = UiKit.font().get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_label.text = _text if width <= room else _in_two_lines(_text)
	reset_size()
	position = Vector2((area.x - size.x) * 0.5, TOP)
	pivot_offset = size * 0.5


## Breaks at the space nearest the middle.
static func _in_two_lines(text: String) -> String:
	var best: int = -1
	for i: int in text.length():
		if text[i] == " " and (best < 0 or absi(i * 2 - text.length()) < absi(best * 2 - text.length())):
			best = i
	return text if best < 0 else text.substr(0, best) + "\n" + text.substr(best + 1)
