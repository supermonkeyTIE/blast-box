class_name MainMenu
extends Screen
## Title screen over the live hovering box.

signal play_pressed
signal shop_pressed
signal maps_pressed
signal mute_toggled(muted: bool)

const TITLE: Texture2D = preload("res://assets/ui/title.png")

var _coins: HBoxContainer
var _best: Label
var _map: Label
var _mute: Button
var _badge: PanelContainer
var _title: TextureRect
var _play: Button


func refresh() -> void:
	var map: MapDef = Catalog.find(Catalog.KIND_MAP, save.equipped[Catalog.KIND_MAP]) as MapDef
	UiKit.set_coins(_coins, save.coins)
	_best.text = "BEST  %d M" % save.best_for(map.id)
	_map.text = "%s   %s COINS" % [map.display_name, map.multiplier_text()]
	_mute.text = "SOUND OFF" if save.muted else "SOUND ON"
	_badge.visible = save.can_afford_upgrade()


func _build() -> void:
	var column: VBoxContainer = UiKit.column(8)
	_page(24).add_child(column)

	var top: HBoxContainer = UiKit.row(12)
	_mute = _button("", 20, UiKit.SLATE, func() -> void: mute_toggled.emit(not save.muted), 8)
	_mute.custom_minimum_size.x = 150
	_coins = UiKit.coin_row(34)
	top.add_child(_mute)
	top.add_child(UiKit.spacer())
	top.add_child(_coins)
	column.add_child(top)

	_title = TextureRect.new()
	_title.texture = TITLE
	_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_title)
	column.add_child(UiKit.spacer())

	_best = UiKit.label("", 34, Color.WHITE, true)
	_map = UiKit.label("", 22, Color.WHITE, true)
	column.add_child(_best)
	column.add_child(_map)

	_play = _button("PLAY", 50, UiKit.YELLOW, func() -> void: play_pressed.emit(), 14)
	_play.custom_minimum_size.x = 400
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_play)

	var row: HBoxContainer = UiKit.row(16)
	var shop: Button = _button("SHOP", 30, UiKit.CYAN, func() -> void: shop_pressed.emit())
	var maps: Button = _button("MAPS", 30, UiKit.ORANGE, func() -> void: maps_pressed.emit())
	shop.custom_minimum_size.x = 192
	maps.custom_minimum_size.x = 192
	_badge = UiKit.badge(shop)
	row.add_child(shop)
	row.add_child(maps)
	column.add_child(row)


func _layout() -> void:
	_title.custom_minimum_size.y = 140.0 if is_portrait() else 150.0


func _unhandled_input(event: InputEvent) -> void:
	if is_armed() and _is_space(event):
		get_viewport().set_input_as_handled()
		clicked.emit()
		play_pressed.emit()
