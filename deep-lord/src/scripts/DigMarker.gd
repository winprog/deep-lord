extends MeshInstance3D
## 待挖标记:整块土块通体高亮。
## 一个罩住土块的盒子,六个面均匀发黄光——"这块被选中点亮"。
## 不加边框/不加辉光/不挑面,极端简单的通体渲染。


const _DIG_MARKER_SHADER := preload("res://src/shaders/dig_marker.gdshader")


func _ready() -> void:
	# 通体一致:水平 x/z 与土块正身同宽(1.0),相邻块盒子刚好贴合、互不重叠,
	# 不会在相接处叠加出"框"线;垂直 y 要高过土块顶(Body0.95+Top0.06→0.535),顶面才探得出来。
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 1.14, 1.0)
	mesh = box

	# 材质参数暴露给场景层,以后换色/调光不用动 shader 文件
	var mat := ShaderMaterial.new()
	mat.shader = _DIG_MARKER_SHADER
	material_override = mat