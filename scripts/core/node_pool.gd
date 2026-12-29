class_name NodePool
extends RefCounted
## Fixed set of pre-instantiated obstacles. Grows only if a layout ever exceeds the budget.

var created: int = 0
var _scene: PackedScene
var _parent: Node
var _free: Array[Obstacle] = []


func _init(scene: PackedScene, parent: Node, count: int) -> void:
	_scene = scene
	_parent = parent
	for i: int in count:
		_free.append(_create())


func acquire() -> Obstacle:
	return _create() if _free.is_empty() else _free.pop_back()


func release(node: Obstacle) -> void:
	node.deactivate()
	_free.append(node)


func _create() -> Obstacle:
	var node: Obstacle = _scene.instantiate() as Obstacle
	_parent.add_child(node)
	node.deactivate()
	created += 1
	return node
