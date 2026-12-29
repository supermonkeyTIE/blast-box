class_name Screen
extends Control
## Base for full-window screens. Hidden until opened; clicks pass through empty areas.

signal clicked

const LOCKOUT_MSEC: int = 350

var save: SaveData
var _opened_at: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()
	resized.connect(_layout)


func open() -> void:
	_opened_at = Time.get_ticks_msec()
	visible = true
	refresh()
	_layout()


func close() -> void:
	visible = false


## Guards against the click that ended the run also pressing something here.
func is_armed() -> bool:
	return visible and Time.get_ticks_msec() - _opened_at >= LOCKOUT_MSEC


func is_portrait() -> bool:
	return size.x < size.y


func refresh() -> void:
	pass


func _build() -> void:
	pass


func _layout() -> void:
	pass


func _page(margin: int) -> MarginContainer:
	var page: MarginContainer = MarginContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, margin)
	add_child(page)
	return page


## Button that clicks audibly and reports through `action`.
func _button(text: String, font_size: int, color: Color, action: Callable, pad: int = 12) -> Button:
	var node: Button = UiKit.button(text, font_size, color, pad)
	node.pressed.connect(func() -> void:
		clicked.emit()
		action.call())
	return node


static func _is_space(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	return key != null and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER]
