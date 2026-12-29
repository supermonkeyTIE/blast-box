class_name GameOverScreen
extends Screen
## Results card. Space, the retry button or a click outside the card restarts at once.

signal retry_pressed
signal double_pressed
signal shop_pressed
signal menu_pressed

var busy: bool = false

var _card: PanelContainer
var _title: Label
var _height: Label
var _best: Label
var _earned: Label
var _total: Label
var _news: Label
var _retry: Button
var _double: Button
var _badge: PanelContainer
var _others: Array[Button] = []


## `news` announces e.g. a freshly unlocked map; empty hides the line.
func show_results(height: int, best: int, is_best: bool, raw: int, map: MapDef, news: String, can_double: bool) -> void:
	busy = false
	var earned: int = roundi(raw * map.coin_multiplier)
	_title.text = "NEW BEST!" if is_best else map.defeat_text
	_title.label_settings.font_color = UiKit.YELLOW if is_best else UiKit.ORANGE
	_height.text = "%d M" % height
	_best.text = "BEST  %d M" % best
	_earned.text = "+%d COINS" % earned
	if map.coin_multiplier > 1.0:
		_earned.text += "   (%d at %s)" % [raw, map.multiplier_text()]
	_news.text = news
	_news.visible = not news.is_empty()
	_double.visible = can_double and earned > 0
	_double.text = "2x COINS  +%d  (AD)" % earned
	_double.disabled = false
	open()
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2.ONE * 0.7
	var tween: Tween = create_tween()
	tween.tween_property(_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_busy(value: bool) -> void:
	busy = value
	_retry.disabled = value
	for button: Button in _others:
		button.disabled = value


func mark_doubled(success: bool) -> void:
	set_busy(false)
	_double.text = "COINS DOUBLED!" if success else "NO AD AVAILABLE"
	_double.disabled = true
	refresh()


func refresh() -> void:
	_total.text = "TOTAL  %d" % save.coins
	_badge.visible = save.can_afford_upgrade()


func _build() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.08, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_do(retry_pressed))
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiKit.framed(UiKit.PANEL, UiKit.YELLOW, 28, 24, 6))
	center.add_child(_card)
	var column: VBoxContainer = UiKit.column(8)
	column.custom_minimum_size.x = 430
	_card.add_child(column)
	_title = UiKit.label("", 48, UiKit.ORANGE)
	_height = UiKit.label("", 82)
	_best = UiKit.label("", 24, UiKit.SOFT)
	_earned = UiKit.label("", 28, UiKit.YELLOW)
	_total = UiKit.label("", 20, UiKit.SOFT)
	_news = UiKit.label("", 22, UiKit.CYAN)
	for line: Label in [_title, _height, _best, _earned, _total, _news]:
		column.add_child(line)
	_double = _button("", 24, UiKit.GREEN, func() -> void: _do(double_pressed), 10)
	column.add_child(_double)
	_retry = _button("RETRY" if DisplayServer.is_touchscreen_available() else "RETRY  (SPACE)", 34, UiKit.YELLOW, func() -> void: _do(retry_pressed), 14)
	column.add_child(_retry)
	var row: HBoxContainer = UiKit.row(12)
	var shop: Button = _button("SHOP", 24, UiKit.CYAN, func() -> void: _do(shop_pressed), 9)
	var menu: Button = _button("MENU", 24, UiKit.SLATE, func() -> void: _do(menu_pressed), 9)
	_badge = UiKit.badge(shop)
	for button: Button in [shop, menu]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	column.add_child(row)
	_others = [_double, shop, menu]


func _do(action: Signal) -> void:
	if is_armed() and not busy:
		action.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _is_space(event) and is_armed() and not busy:
		get_viewport().set_input_as_handled()
		clicked.emit()
		retry_pressed.emit()
