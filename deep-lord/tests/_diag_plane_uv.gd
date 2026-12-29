extends SceneTree
## 一次性诊断:PlaneMesh / QuadMesh 顶点、法线朝向、UV 布局。
## 目的:确定旋转到面朝上所需 rotation,并确认 UV 0..1 是否全图映射。

func _initialize() -> void:
	for cls in [PlaneMesh, QuadMesh]:
		var m: PrimitiveMesh = cls.new()
		m.size = Vector2(1.0, 1.0)
		var arrays: Array = m.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		print("== class=", cls)
		for i in range(verts.size()):
			print("  v%d pos=%s nrm=%s uv=%s" % [i, verts[i], norms[i], uvs[i]])
	quit(0)