class_name ShopScreen
extends Screen
## Four-tab shop. Buys through SaveData and reports what happened; the live 3D preview is
## the real box behind the panel, driven by `previewed`.

signal closed
signal changed
signal purchased
signal denied
signal previewed(kind: StringName, id: StringName)

const TAB_UPGRADES: StringName = &"upgrade"
const TABS: Array[Array] = [
	[TAB_UPGRADES, "UPGRADES"], [Catalog.KIND_SKIN, "BOX SKINS"], [Catalog.KIND_BLAST, "BLAST FX"],
	[Catalog.KIND_TRAIL, "TRAILS"],
]

var tab: StringName = TAB_UPGRADES
var preview_id: StringName = &""

var _panel: PanelContainer
var _coins: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tabs: Dictionary[StringName, Button] = {}


func open() -> void:
	tab = TAB_UPGRADES
	preview_id = &""
	super.open()


func select_tab(id: StringName) -> void:
	tab = id
	preview_id = save.equipped.get(id, &"")
	previewed.emit(tab, preview_id)
	refresh()
	_scroll.scroll_vertical = 0


func buy_upgrade(id: StringName) -> void:
	_report(save.buy_upgrade(id))


## Row action: previews, and buys or equips when the button itself was pressed.
func buy_or_equip(kind: StringName, id: StringName) -> void:
	preview_id = id
	var had: bool = save.owns(kind, id)
	if not had and not save.buy(kind, id):
		_report(false)
	else:
		save.equip(kind, id)
		if had:
			changed.emit()
			refresh()
		else:
			_report(true)
	previewed.emit(kind, id)


func preview(kind: StringName, id: StringName) -> void:
	preview_id = id
	previewed.emit(kind, id)
	refresh()


func refresh() -> void:
	UiKit.set_coins(_coins, save.coins)
	for id: StringName in _tabs:
		UiKit.paint(_tabs[id], UiKit.YELLOW if id == tab else UiKit.SLATE, 9)
	UiKit.clear(_list)
	if tab == TAB_UPGRADES:
		for entry: Dictionary in Catalog.UPGRADES:
			_list.add_child(_upgrade_row(entry))
	else:
		for item: Resource in Catalog.items(tab):
			_list.add_child(_item_row(item))


func _report(success: bool) -> void:
	if success:
		purchased.emit()
		changed.emit()
	else:
		denied.emit()
	refresh()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.framed(UiKit.PANEL, UiKit.YELLOW, 24, 16))
	add_child(_panel)
	var column: VBoxContainer = UiKit.column(12)
	_panel.add_child(column)

	var header: HBoxContainer = UiKit.row(12)
	header.add_child(_button("BACK", 22, UiKit.ORANGE, func() -> void: closed.emit(), 7))
	header.add_child(UiKit.spacer())
	header.add_child(UiKit.label("SHOP", 34))
	header.add_child(UiKit.spacer())
	_coins = UiKit.coin_row(30)
	header.add_child(_coins)
	column.add_child(header)

	var tabs: HBoxContainer = UiKit.row(8)
	for entry: Array in TABS:
		var id: StringName = entry[0]
		var button: Button = _button(entry[1], 18, UiKit.SLATE, select_tab.bind(id), 9)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs[id] = button
		tabs.add_child(button)
	column.add_child(tabs)

	var scroll: ScrollContainer = ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = UiKit.column(9)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func _layout() -> void:
	var margin: float = 18.0
	if is_portrait():
		_panel.position = Vector2(margin, size.y * 0.36)
		_panel.size = Vector2(size.x - margin * 2.0, size.y * 0.64 - margin)
	else:
		_panel.position = Vector2(size.x * 0.43, margin)
		_panel.size = Vector2(size.x * 0.57 - margin, size.y - margin * 2.0)


func _row_card(highlight: bool) -> Array[Container]:
	var card: PanelContainer = PanelContainer.new()
	var border: Color = UiKit.CYAN if highlight else Color(UiKit.SLATE, 0.9)
	card.add_theme_stylebox_override("panel", UiKit.framed(Color("1d2740"), border, 14, 10, 3))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var row: HBoxContainer = UiKit.row(14)
	card.add_child(row)
	var texts: VBoxContainer = UiKit.column(5)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(texts)
	return [card, row, texts]


func _left(text: String, font_size: int, color: Color) -> Label:
	var node: Label = UiKit.label(text, font_size, color)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return node


func _action(text: String, color: Color, action: Callable) -> Button:
	# The outcome has its own sound, so no extra click here.
	var node: Button = UiKit.button(text, 22, color, 9)
	node.custom_minimum_size.x = 142
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.pressed.connect(action)
	return node


func _upgrade_row(entry: Dictionary) -> Control:
	var id: StringName = entry["id"]
	var level: int = save.level(id)
	var values: Array = entry["values"]
	var cost: int = save.upgrade_cost(id)
	var parts: Array[Container] = _row_card(false)
	parts[2].add_child(_left(entry["name"], 23, Color.WHITE))
	var stat: String = entry["unit"] % values[level]
	if cost >= 0:
		stat += "  >  " + entry["unit"] % values[level + 1]
	parts[2].add_child(_left(stat, 17, UiKit.SOFT))
	var bar: HBoxContainer = UiKit.row(6)
	for i: int in values.size() - 1:
		var segment: Panel = Panel.new()
		segment.custom_minimum_size = Vector2(0, 14)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segment.add_theme_stylebox_override("panel", UiKit.box(UiKit.GREEN if i < level else Color("0e1422"), 5, 0))
		bar.add_child(segment)
	parts[2].add_child(bar)
	var button: Button = _action("MAX" if cost < 0 else str(cost),
			UiKit.YELLOW if cost >= 0 and save.coins >= cost else UiKit.SLATE, buy_upgrade.bind(id))
	button.disabled = cost < 0
	parts[1].add_child(button)
	return parts[0]


func _item_row(item: Resource) -> Control:
	var id: StringName = item.get("id")
	var kind: StringName = tab
	var parts: Array[Container] = _row_card(id == preview_id)
	parts[2].add_child(_left(item.get("display_name"), 23, Color.WHITE))
	parts[2].add_child(_left(item.get("description"), 17, UiKit.SOFT))
	var cost: int = item.get("cost")
	var text: String = str(cost)
	var color: Color = UiKit.YELLOW if save.coins >= cost else UiKit.SLATE
	if save.equipped[kind] == id:
		text = "EQUIPPED"
		color = UiKit.GREEN
	elif save.owns(kind, id):
		text = "EQUIP"
		color = UiKit.CYAN
	parts[1].add_child(_action(text, color, buy_or_equip.bind(kind, id)))
	# Tapping anywhere else on the row previews it.
	parts[0].gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			preview(kind, id))
	return parts[0]
