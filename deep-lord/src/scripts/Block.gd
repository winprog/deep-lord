extends Node3D
## 土块本体:泥面 + 待挖选中黄光,一体化单次绘制。
## 不再叠加第二个罩盒 —— 选中状态作为 uniform 传进土块自身材质,
## fragment 里直接混入黄光。画面上只有土块自己的那一组面,
## 相邻格/空地之间不存在任何第二张共面,共面冲突从物理上根除。
## 状态由地牢下单时 set_dig_selected(true/false) 传入。
##
## DK 领地主观感:紧贴领地的土块是"临朝土块"——
##   - 立面(Body)自动换成砖墙纹理,和领主地板上的砖墙呼应;
##   - 顶面(Top)自动换成领地泥板纹理,像踩上了半块领主地板;
##   - 按 Dungeon 决定的间隔,部分砖墙的墙头支起火把照明(暖橙点光)。

const DIRT_TEX := preload("res://src/assets/textures/wall_dirt.png")
const BRICK_TEX := preload("res://src/assets/textures/wall_brick.png")
const TERRITORY_TEX := preload("res://src/assets/textures/floor_territory.png")
const BLOCK_SHADER := preload("res://src/shaders/block.gdshader")

## 火把:暖橙光 + 木杆 + 发光火苗。全部用内置几何与 StandardMaterial3D
## 自带 albedo/emission 属性,不写自定义 shader,也不与任何墙面共面。
const TORCH_COLOR := Color(1.0, 0.62, 0.32)
const TORCH_ENERGY := 1.5
const TORCH_RANGE := 4.5

var _body_mat: ShaderMaterial
var _top_mat: ShaderMaterial
var _wall := false            # 当前是否为临朝砖墙模式(惰性切换,避免每块反复刷)
var _torch := false           # 当前是否已挂墙头火把
var _torch_root: Node3D       # 火把节点组(光 + 杆 + 火苗)


func _ready() -> void:
	# 每块土独享两份材质实例:立面(Body)和顶面(Top)各一份,
	# 选中状态统一透传,砖墙/泥板切换只换 albedo_tex,不新增任何几何面。
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = BLOCK_SHADER
	_body_mat.set_shader_parameter("albedo_tex", DIRT_TEX)
	_body_mat.set_shader_parameter("dig_selected", false)
	_top_mat = ShaderMaterial.new()
	_top_mat.shader = BLOCK_SHADER
	_top_mat.set_shader_parameter("albedo_tex", DIRT_TEX)
	_top_mat.set_shader_parameter("dig_selected", false)
	var body: MeshInstance3D = _mesh_node("Body")
	var top: MeshInstance3D = _mesh_node("Top")
	if body != null:
		body.material_override = _body_mat
	if top != null:
		top.material_override = _top_mat


## 地牢下单/挖空时调用:true = 点亮整块(顶面+立面),false = 恢复泥色
func set_dig_selected(selected: bool) -> void:
	if _body_mat != null:
		_body_mat.set_shader_parameter("dig_selected", selected)
	if _top_mat != null:
		_top_mat.set_shader_parameter("dig_selected", selected)


## 临朝土块模式切换:由 Dungeon 在领地扩张时按"是否邻接领地"调用。
## wall=true  → 立面换砖墙、顶面换领地泥板(像誓约延伸到了墙面上);
## wall=false → 恢复普通泥块。只改两张已有材质里的纹理引用,零新增面。
func set_wall_mode(wall: bool, torch: bool) -> void:
	if wall == _wall and torch == _torch:
		return
	_wall = wall
	_torch = torch
	if _body_mat == null:
		return  # _ready 尚未跑(少见),交给下次调用
	if wall:
		_body_mat.set_shader_parameter("albedo_tex", BRICK_TEX)
		_top_mat.set_shader_parameter("albedo_tex", TERRITORY_TEX)
	else:
		_body_mat.set_shader_parameter("albedo_tex", DIRT_TEX)
		_top_mat.set_shader_parameter("albedo_tex", DIRT_TEX)
	if _torch:
		_ensure_torch()
	else:
		_kill_torch()


## 在墙头支起一组火把:暖橙 OmniLight + 木杆 + 发光火苗。
## 这是挂在新节点组上的独立几何,与砖墙面不在同一平面,无 z-fighting。
func _ensure_torch() -> void:
	if _torch_root != null:
		return
	_torch_root = Node3D.new()
	# 暖橙点光,照亮领地一侧
	var light := OmniLight3D.new()
	light.light_color = TORCH_COLOR
	light.light_energy = TORCH_ENERGY
	light.omni_range = TORCH_RANGE
	light.position = Vector3(0, 1.05, 0)
	_torch_root.add_child(light)
	# 木杆:从墙头顶起的细圆柱
	var stem := MeshInstance3D.new()
	stem.mesh = CylinderMesh.new()
	var cyl: CylinderMesh = stem.mesh
	cyl.top_radius = 0.02
	cyl.bottom_radius = 0.04
	cyl.height = 0.5
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.24, 0.15)
	stem.material_override = wood
	stem.position = Vector3(0, 0.95, 0)
	_torch_root.add_child(stem)
	# 火苗:自发光暖橙小球(StandardMaterial3D 内置 emission)
	var flame := MeshInstance3D.new()
	flame.mesh = SphereMesh.new()
	var sph: SphereMesh = flame.mesh
	sph.radius = 0.1
	sph.height = 0.18
	var fire := StandardMaterial3D.new()
	fire.albedo_color = TORCH_COLOR
	fire.emission_enabled = true
	fire.emission = TORCH_COLOR
	fire.emission_energy_multiplier = 1.8
	flame.material_override = fire
	flame.position = Vector3(0, 1.28, 0)
	_torch_root.add_child(flame)
	add_child(_torch_root)


func _kill_torch() -> void:
	if _torch_root != null:
		_torch_root.queue_free()
		_torch_root = null


func _mesh_node(path: String) -> MeshInstance3D:
	var node := get_node_or_null(path)
	return node as MeshInstance3D