class_name ShaderWarmup
extends Node3D
## Draws effect materials for a few frames, too small to see, so browsers compile their
## shaders behind the menu instead of on the first shot of a run.

const FRAMES: int = 4
const SPECK: float = 0.002
const IN_VIEW: Vector3 = Vector3(0.0, 0.0, -4.0)

var _left: int = 0


func _ready() -> void:
	set_process(false)


## Particles and MultiMeshes use a different shader variant than plain meshes.
func add(mesh: Mesh, material: Material, instanced: bool) -> void:
	var node: GeometryInstance3D
	if instanced:
		var many: MultiMeshInstance3D = MeshLib.make_multimesh(mesh, 1, true)
		many.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		many.multimesh.set_instance_color(0, Color.WHITE)
		many.multimesh.visible_instance_count = 1
		node = many
	else:
		var single: MeshInstance3D = MeshInstance3D.new()
		single.mesh = mesh
		node = single
	node.material_override = material
	show_speck(node)


## Takes ownership of `node` and frees it after a few frames.
func show_speck(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * SPECK
	node.position = IN_VIEW
	add_child(node)
	_left = FRAMES
	set_process(true)


func is_busy() -> bool:
	return _left > 0


func _process(_delta: float) -> void:
	_left -= 1
	if _left <= 0:
		set_process(false)
		for child: Node in get_children():
			child.queue_free()
