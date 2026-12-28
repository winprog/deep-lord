extends Node3D
## 土块本体:泥面 + 待挖选中黄光,一体化单次绘制。
## 不再叠加第二个罩盒 —— 选中状态作为 uniform 传进土块自身材质,
## fragment 里直接混入黄光。画面上只有土块自己的那一组面,
## 相邻格/空地之间不存在任何第二张共面,共面冲突从物理上根除。
## 状态由地牢下单时 set_dig_selected(true/false) 传入。

const DIRT_TEX := preload("res://src/assets/textures/wall_dirt.png")
const BLOCK_SHADER := preload("res://src/shaders/block.gdshader")

var _material: ShaderMaterial


func _ready() -> void:
	# 每块土独享一份材质实例:选中状态不串块。
	# 旧方案新建第二个盒子,天然失败;这里只 new 材质,面还是原来那组。
	_material = ShaderMaterial.new()
	_material.shader = BLOCK_SHADER
	_material.set_shader_parameter("albedo_tex", DIRT_TEX)
	_material.set_shader_parameter("dig_selected", false)
	var body: MeshInstance3D = _mesh_node("Body")
	var top: MeshInstance3D = _mesh_node("Top")
	if body != null:
		body.material_override = _material
	if top != null:
		top.material_override = _material


## 地牢下单/挖空时调用:true = 点亮整块(顶面+立面),false = 恢复泥色
func set_dig_selected(selected: bool) -> void:
	if _material != null:
		_material.set_shader_parameter("dig_selected", selected)


func _mesh_node(path: String) -> MeshInstance3D:
	var node := get_node_or_null(path)
	return node as MeshInstance3D