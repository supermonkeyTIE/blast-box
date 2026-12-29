class_name MapScreen
extends Screen
## Map cards. Selecting one re-themes the live shaft behind the screen.

signal closed
signal changed
signal purchased
signal denied

var _cards: BoxContainer
var _coins: HBoxContainer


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
	for map: MapDef in Catalog.MAPS:
		_cards.add_child(_card(map))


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
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_cards)


func _layout() -> void:
	_cards.vertical = is_portrait()


func _card(map: MapDef) -> Control:
	var selected: bool = save.equipped[Catalog.KIND_MAP] == map.id
	var unlocked: bool = save.owns(Catalog.KIND_MAP, map.id)
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	for i: int in 3:
		var pip: Panel = Panel.new()
		pip.custom_minimum_size = Vector2(34, 12)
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
