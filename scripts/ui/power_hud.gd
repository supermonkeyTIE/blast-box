class_name PowerHud
extends Control
## Pickup banner in the middle and one timer bar per running powerup in the top left corner.

const BAR_WIDTH: float = 190.0
const BANNER_TIME: float = 1.1

var _rows: Dictionary[Powerups.Kind, PanelContainer] = {}
var _bars: Dictionary[Powerups.Kind, ColorRect] = {}
var _column: VBoxContainer
var _banner: Label
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column = UiKit.column(8)
	_column.position = Vector2(20.0, 22.0)
	add_child(_column)
	for kind: Powerups.Kind in [Powerups.Kind.SHIELD, Powerups.Kind.FRENZY, Powerups.Kind.SURGE]:
		_add_row(kind)
	_banner = UiKit.label("", 58, Color.WHITE, true)
	_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner.anchor_top = 0.32
	_banner.anchor_bottom = 0.32
	_banner.offset_bottom = 80.0
	_banner.visible = false
	add_child(_banner)


func announce(kind: Powerups.Kind) -> void:
	_banner.text = Powerups.TITLES[kind] + "!"
	_banner.label_settings.font_color = Powerups.COLORS[kind].lightened(0.2)
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2.ONE * 0.5
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_property(_banner, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tween.tween_interval(BANNER_TIME - 0.5)
	_tween.tween_property(_banner, "modulate:a", 0.0, 0.28)
	_tween.tween_callback(_banner.hide)


func dismiss() -> void:
	if _tween != null:
		_tween.kill()
	_banner.visible = false
	for row: PanelContainer in _rows.values():
		row.visible = false


func refresh(powerups: Powerups) -> void:
	for kind: Powerups.Kind in _rows:
		var share: float = powerups.share_left(kind)
		_rows[kind].visible = share > 0.0
		_bars[kind].size.x = BAR_WIDTH * share


func _add_row(kind: Powerups.Kind) -> void:
	var color: Color = Powerups.COLORS[kind]
	var row: PanelContainer = PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override("panel", UiKit.framed(UiKit.PANEL, color, 14, 6, 3))
	row.visible = false
	var stack: VBoxContainer = UiKit.column(4)
	var title: Label = UiKit.label(Powerups.TITLES[kind], 20, color.lightened(0.35))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	stack.add_child(title)
	var track: ColorRect = ColorRect.new()
	track.custom_minimum_size = Vector2(BAR_WIDTH, 9.0)
	track.color = UiKit.SLATE
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar: ColorRect = ColorRect.new()
	bar.size = Vector2(BAR_WIDTH, 9.0)
	bar.color = color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(bar)
	stack.add_child(track)
	row.add_child(stack)
	_column.add_child(row)
	_rows[kind] = row
	_bars[kind] = bar
