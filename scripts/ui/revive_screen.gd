class_name ReviveScreen
extends Screen
## One-time offer between touching the hazard and the results. Expires by itself.

signal accepted
signal declined

const OFFER_SECONDS: float = 5.0

var hazard_name: String = "SLAG"

var _left: float = 0.0
var _busy: bool = false
var _timer: ProgressBar
var _detail: Label
var _accept: Button
var _decline: Button


func open() -> void:
	_left = OFFER_SECONDS
	_busy = false
	super.open()


func refresh() -> void:
	_detail.text = "Launch 15 m above the %s!" % hazard_name.to_lower()
	_accept.disabled = _busy
	_decline.disabled = _busy


func accept() -> void:
	if is_armed() and not _busy:
		_busy = true
		refresh()
		accepted.emit()


func decline() -> void:
	if is_armed() and not _busy:
		_busy = true
		declined.emit()


func _process(delta: float) -> void:
	if not visible or _busy:
		return
	_left -= TimeFx.real_delta(delta)
	_timer.value = _left / OFFER_SECONDS
	if _left <= 0.0:
		decline()


func _build() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.08, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.framed(UiKit.PANEL, UiKit.CYAN, 28, 26, 6))
	center.add_child(card)
	var column: VBoxContainer = UiKit.column(14)
	card.add_child(column)
	column.add_child(UiKit.label("EMERGENCY\nTHRUSTER", 46, UiKit.CYAN))
	_detail = UiKit.label("", 24, UiKit.SOFT)
	column.add_child(_detail)
	_timer = ProgressBar.new()
	_timer.max_value = 1.0
	_timer.step = 0.0
	_timer.show_percentage = false
	_timer.custom_minimum_size.y = 14
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer.add_theme_stylebox_override("background", UiKit.box(Color("0e1422"), 6, 0))
	_timer.add_theme_stylebox_override("fill", UiKit.box(UiKit.ORANGE, 6, 0))
	column.add_child(_timer)
	_accept = _button("REVIVE  (WATCH AD)", 32, UiKit.YELLOW, accept, 16)
	column.add_child(_accept)
	_decline = _button("NO THANKS", 22, UiKit.SLATE, decline, 8)
	column.add_child(_decline)


func _unhandled_input(event: InputEvent) -> void:
	if is_armed() and _is_space(event):
		get_viewport().set_input_as_handled()
		decline()
