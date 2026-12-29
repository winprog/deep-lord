extends SceneTree
## 一次性验证:Floor.tscn 实例化后 mesh 应为 PlaneMesh,顶面 UV=0..1,表面材质存在。

func _initialize() -> void:
	var scene := load("res://src/scenes/Floor.tscn")
	var floor_node: MeshInstance3D = scene.instantiate()
	var mesh := floor_node.mesh
	print("mesh_class=", mesh.get_class())
	if mesh is PlaneMesh:
		var arr: Array = mesh.surface_get_arrays(0)
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		print("plane_uv=", uvs)
	var mat: BaseMaterial3D = mesh.surface_get_material(0)
	print("has_material=", mat != null)
	floor_node.free()
	quit(0)