@tool
extends EditorScenePostImport
## Points every imported model at the one shared palette material.

const PALETTE: String = "res://assets/materials/palette.tres"


func _post_import(scene: Node) -> Object:
	var material: Material = load(PALETTE)
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for surface: int in mesh.get_surface_count():
			mesh.surface_set_material(surface, material)
	return scene
