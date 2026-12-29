class_name MapScreen
extends Screen
## Map cards, three to a page. Selecting one re-themes the live shaft behind the screen.

signal closed
signal changed
signal purchased
signal denied

const PER_PAGE: int = 3

var page: int = 0

var _cards: BoxContainer
var _dots: HBoxContainer
var _previous: Button
var _next: Button
var _coins: HBoxContainer


func open() -> void:
	for i: int in Catalog.MAPS.size():
		if Catalog.MAPS[i].id == save.equipped[Catalog.KIND_MAP]:
			page = i / PER_PAGE
	super.open()


func page_count() -> int:
	return ceili(Catalog.MAPS.size() / float(PER_PAGE))


func turn_page(step: int) -> void:
	page = clampi(page + step, 0, page_count() - 1)
	refresh()


func choose(id: StringName) -> void:
	if save.owns(Catalog.KIND_MAP, id):
		clicked.emit()
	elif save.buy(Catalog.KIND_MAP, id):
		purchased.emit()
	else:
		denied.emit()
		return
	save.equip(Catalog.KIND_MAP, id)
	changed.emit()
	refresh()


func refresh() -> void:
	UiKit.set_coins(_coins, save.coins)
	UiKit.clear(_cards)
	for map: MapDef in Catalog.MAPS.slice(page * PER_PAGE, (page + 1) * PER_PAGE):
		_cards.add_child(_card(map))
	_size_cards()
	_previous.disabled = page == 0
	_next.disabled = page == page_count() - 1
	for i: int in _dots.get_child_count():
		(_dots.get_child(i) as Panel).add_theme_stylebox_override("panel",
				UiKit.box(Color.WHITE if i == page else UiKit.SLATE, 9, 0))


func _build() -> void:
	var column: VBoxContainer = UiKit.column(12)
	_page(24).add_child(column)
	var header: HBoxContainer = UiKit.row(12)
	header.add_child(_button("BACK", 24, UiKit.ORANGE, func() -> void: closed.emit(), 8))
	header.add_child(UiKit.spacer())
	header.add_child(UiKit.label("SELECT MAP", 42, Color.WHITE, true))
	header.add_child(UiKit.spacer())
	_coins = UiKit.coin_row(34)
	header.add_child(_coins)
	column.add_child(header)
	column.add_child(UiKit.spacer())
	_cards = BoxContainer.new()
	_cards.add_theme_constant_override("separation", 16)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_cards)
	var pager: HBoxContainer = UiKit.row(18)
	_previous = _button("<", 26, UiKit.YELLOW, turn_page.bind(-1), 6)
	_next = _button(">", 26, UiKit.YELLOW, turn_page.bind(1), 6)
	_dots = UiKit.row(10)
	for i: int in page_count():
		var dot: Panel = Panel.new()
		dot.custom_minimum_size = Vector2(18, 18)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots.add_child(dot)
	for button: Button in [_previous, _next]:
		button.custom_minimum_size.x = 92
	pager.add_child(_previous)
	pager.add_child(_dots)
	pager.add_child(_next)
	column.add_child(pager)


func _layout() -> void:
	_cards.vertical = is_portrait()
	_size_cards()


## Every page uses the same card width, also when it is not full.
func _size_cards() -> void:
	var width: float = 0.0 if is_portrait() else floorf((size.x - 48.0 - 16.0 * (PER_PAGE - 1)) / PER_PAGE)
	for card: Control in _cards.get_children():
		card.custom_minimum_size.x = width


func _card(map: MapDef) -> Control:
	var selected: bool = save.equipped[Catalog.KIND_MAP] == map.id
	var unlocked: bool = save.owns(Catalog.KIND_MAP, map.id)
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.framed(
			UiKit.PANEL, map.accent if unlocked else Color("46526e"), 20, 14, 6 if selected else 3))
	var column: VBoxContainer = UiKit.column(7)
	card.add_child(column)
	column.add_child(UiKit.label(map.display_name, 26, map.accent.lightened(0.3)))
	var tagline: Label = UiKit.label(map.tagline, 17, UiKit.SOFT)
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.custom_minimum_size.x = 200
	column.add_child(tagline)

	var pips: HBoxContainer = UiKit.row(6)
	pips.add_child(UiKit.label("DANGER ", 17, UiKit.SOFT))
	for i: int in 5:
		var pip: Panel = Panel.new()
		pip.custom_minimum_size = Vector2(26, 12)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.add_theme_stylebox_override("panel", UiKit.box(
				map.hazard_mid if i < map.difficulty else Color("0e1422"), 5, 0))
		pips.add_child(pip)
	column.add_child(pips)
	column.add_child(UiKit.label("%s COINS     BEST %d M" % [
		map.multiplier_text(), save.best_for(map.id)], 20, UiKit.YELLOW))

	var button: Button
	if unlocked:
		button = UiKit.button("SELECTED" if selected else "SELECT", 24, UiKit.GREEN if selected else UiKit.CYAN, 9)
	else:
		column.add_child(UiKit.label("OR REACH %d M ON ANY MAP" % map.unlock_height, 16, UiKit.SOFT))
		button = UiKit.button("UNLOCK  %d" % map.unlock_coins, 24,
				UiKit.YELLOW if save.coins >= map.unlock_coins else UiKit.SLATE, 9)
	button.pressed.connect(choose.bind(map.id))
	column.add_child(button)
	return card
