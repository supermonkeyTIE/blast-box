class_name UiKit
extends RefCounted
## Shared look for every screen, built from flat style boxes (no textures, few draw calls).

const INK: Color = Color("12161f")
const PANEL: Color = Color("141b2bf2")
const SLATE: Color = Color("2a3854")
const YELLOW: Color = Color("ffc21a")
const ORANGE: Color = Color("ff7a1a")
const GREEN: Color = Color("3fce6b")
const CYAN: Color = Color("29cfe0")
const SOFT: Color = Color("b8c8ea")

static var _bold: FontVariation


static func font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.9
	return _bold


static func box(color: Color, radius: int = 16, pad: int = 14, lip: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad + 6
	style.content_margin_right = pad + 6
	style.content_margin_top = pad
	style.content_margin_bottom = pad
	if lip.a > 0.0:
		style.border_width_bottom = 6
		style.border_color = lip
	return style


static func framed(color: Color, border: Color, radius: int = 20, pad: int = 18, width: int = 4) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(color, radius, pad)
	style.set_border_width_all(width)
	style.border_color = border
	return style


static func label(text: String, size: int, color: Color = Color.WHITE, outline: bool = false) -> Label:
	var node: Label = Label.new()
	var settings: LabelSettings = LabelSettings.new()
	settings.font = font()
	settings.font_size = size
	settings.font_color = color
	if outline:
		settings.outline_size = maxi(size / 5, 6)
		settings.outline_color = INK
	node.label_settings = settings
	node.text = text
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func button(text: String, size: int, color: Color = YELLOW, pad: int = 12) -> Button:
	var node: Button = Button.new()
	node.text = text
	# Space is a game key; focus would make it press buttons.
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_override("font", font())
	node.add_theme_font_size_override("font_size", size)
	paint(node, color, pad)
	return node


static func paint(node: Button, color: Color, pad: int = 12) -> void:
	var ink: Color = INK if color.get_luminance() > 0.32 else Color.WHITE
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, ink)
	node.add_theme_color_override("font_disabled_color", Color(SOFT, 0.55))
	node.add_theme_stylebox_override("normal", box(color, 16, pad, color.darkened(0.35)))
	node.add_theme_stylebox_override("hover", box(color.lightened(0.14), 16, pad, color.darkened(0.25)))
	node.add_theme_stylebox_override("pressed", box(color.darkened(0.12), 16, pad, color.darkened(0.12)))
	node.add_theme_stylebox_override("disabled", box(Color(SLATE, 0.6), 16, pad, Color(SLATE, 0.35)))


static func coin_icon(size: int) -> Panel:
	var icon: Panel = Panel.new()
	icon.custom_minimum_size = Vector2(size, size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = framed(Color("ffcc2e"), Color("de8f0c"), size / 2, 0, maxi(size / 6, 3))
	icon.add_theme_stylebox_override("panel", style)
	return icon


## Coin icon plus amount; returns the label through the row's metadata-free second child.
static func coin_row(size: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	row.add_child(coin_icon(size))
	row.add_child(label("0", size, YELLOW, true))
	return row


static func set_coins(row: HBoxContainer, amount: int) -> void:
	(row.get_child(1) as Label).text = str(amount)


## Small notification dot in the top right corner of a button.
static func badge(owner: Control) -> PanelContainer:
	var dot: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = framed(Color("ec352e"), Color.WHITE, 15, 0, 3)
	style.content_margin_left = 0
	style.content_margin_right = 0
	dot.add_theme_stylebox_override("panel", style)
	dot.custom_minimum_size = Vector2(30, 30)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_child(label("!", 18))
	owner.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.position += Vector2(8, -10)
	return dot


static func column(gap: int) -> VBoxContainer:
	var node: VBoxContainer = VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func row(gap: int) -> HBoxContainer:
	var node: HBoxContainer = HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	node.alignment = BoxContainer.ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func spacer() -> Control:
	var node: Control = Control.new()
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
