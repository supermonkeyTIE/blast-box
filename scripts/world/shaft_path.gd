class_name ShaftPath
extends RefCounted
## Outline of the shaft: a list of heights with the wall position on either side, joined by
## straight lines. The spawner writes it; walls, camera, aim dots and coins read it.

const HALF: float = 6.0
const FLOOR: float = -80.0

## Changes whenever the outline does, so readers know when to rebuild.
var revision: int = 0
## Running number of the lowest stored knot. Knots keep their number for life.
var first: int = 0

var ys: PackedFloat32Array = PackedFloat32Array()
var lefts: PackedFloat32Array = PackedFloat32Array()
var rights: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	reset()


func reset() -> void:
	first += ys.size()
	ys = PackedFloat32Array([FLOOR])
	lefts = PackedFloat32Array([-HALF])
	rights = PackedFloat32Array([HALF])
	revision += 1


func add(y: float, center: float, half: float) -> void:
	if y <= ys[-1] + 0.01:
		return
	ys.append(y)
	lefts.append(center - half)
	rights.append(center + half)
	revision += 1


## Forgets everything that ends below `y`.
func trim_below(y: float) -> void:
	while ys.size() > 2 and ys[1] < y:
		ys.remove_at(0)
		lefts.remove_at(0)
		rights.remove_at(0)
		first += 1
		revision += 1


func trim_above(y: float) -> void:
	while ys.size() > 1 and ys[-1] > y + 0.01:
		ys.remove_at(ys.size() - 1)
		lefts.remove_at(lefts.size() - 1)
		rights.remove_at(rights.size() - 1)
		# Renumber the rest: a dropped number must not come back for a different wall.
		first += 1000
		revision += 1


## Wall positions at height `y`: x is the left wall, y the right one.
func span(y: float) -> Vector2:
	var i: int = ys.bsearch(y)
	if i <= 0:
		return Vector2(lefts[0], rights[0])
	if i >= ys.size():
		return Vector2(lefts[-1], rights[-1])
	var t: float = (y - ys[i - 1]) / (ys[i] - ys[i - 1])
	return Vector2(lerpf(lefts[i - 1], lefts[i], t), lerpf(rights[i - 1], rights[i], t))


func center(y: float) -> float:
	var at: Vector2 = span(y)
	return (at.x + at.y) * 0.5


func half(y: float) -> float:
	var at: Vector2 = span(y)
	return (at.y - at.x) * 0.5


## Direction a wall faces at height `y`, pointing into the shaft.
func normal(y: float, side: float) -> Vector3:
	var above: Vector2 = span(y + 0.05)
	var below: Vector2 = span(y - 0.05)
	var lean: float = ((above.y - below.y) if side > 0.0 else (above.x - below.x)) / 0.1
	return Vector3(-side, side * lean, 0.0).normalized()
