class_name MeshLib
extends RefCounted
## Pulls raw meshes out of imported .glb scenes for MultiMesh use.


static func first_mesh(scene: PackedScene) -> Mesh:
	var root: Node = scene.instantiate()
	var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		found.push_front(root)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh
	root.free()
	return mesh


## MultiMesh node with an oversized AABB, so moving instances never trigger AABB rebuilds.
static func make_multimesh(mesh: Mesh, capacity: int, colors: bool = false) -> MultiMeshInstance3D:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = colors
	multimesh.mesh = mesh
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.custom_aabb = AABB(Vector3(-50.0, -1.0e5, -20.0), Vector3(100.0, 2.0e5, 40.0))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return node


## Low-poly sphere with a diameter of 1.
static func unit_sphere(material: Material, segments: int, rings: int) -> SphereMesh:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = segments
	sphere.rings = rings
	sphere.material = material
	return sphere
