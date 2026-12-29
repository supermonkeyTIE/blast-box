class_name HeightMarkers
extends Node3D
## Stencilled distance signs on the back wall, reusing three labels.

const SPACING: int = 25

var path: ShaftPath

var _labels: Array[Label3D] = []


func _ready() -> void:
	for i: int in 3:
		var label: Label3D = _make_label()
		label.position.z = ShaftWalls.BACK_Z + 0.2
		add_child(label)
		_labels.append(label)


func warm_up(warmup: ShaderWarmup) -> void:
	var label: Label3D = _make_label()
	label.text = "0123456789 M"
	label.modulate = _labels[0].modulate
	warmup.show_speck(label)


func _make_label() -> Label3D:
	var label: Label3D = Label3D.new()
	label.font_size = 160
	label.pixel_size = 0.0125
	label.outline_size = 0
	return label


func set_map(map: MapDef) -> void:
	for label: Label3D in _labels:
		label.modulate = map.marker_color


func follow(view_y: float) -> void:
	var first: int = maxi(floori(view_y / SPACING), 1)
	for i: int in _labels.size():
		var metres: int = (first + i) * SPACING
		var label: Label3D = _labels[metres / SPACING % _labels.size()]
		if not is_equal_approx(label.position.y, metres):
			label.position.y = metres
			label.text = "%d M" % metres
		label.position.x = path.center(metres)
