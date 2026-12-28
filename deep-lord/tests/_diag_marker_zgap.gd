extends SceneTree
## 诊断:选中黄光已并入土块自身渲染 —— 世界里不存在任何第二个渲染盒。
## 旧方案:独立 DigMarker 罩盒(1.0×1.14×1.0)与土块/地皮/相邻罩盒共面
## (28 处接触),z-fighting 让「选中黄光和材质割裂、渲染不稳定」。
## 根治架构:下单不再 new 盒子,只把状态写进土块自身的材质 uniform,
## 土块就那一组面。诊断两个硬断言:
##   A. 下单前后,世界里的 MeshInstance3D 数量一字不差 —— 零新增几何。
##   B. 每块被选中的土,Body/Top 的共同材质里 dig_selected == true。
## 两者都过 → 0(绿);任一失败 → 非 0(红)。

var world: Node3D
var dungeon: Node
var _frame := 0


func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var hits: Array[String] = []

		# ---- 断言 A:下单零新增几何 ---------------------------------
		var before := _count_meshes(world)
		# 标记一排与空地相邻的土块:(3..7, 8) 全部是 DIRT,
		# 其 z-邻居 (x, 7) 在起始房间内是空地 —— 复现学生实机场景。
		var rect_a := Vector2i(3, 8)
		var rect_b := Vector2i(7, 8)
		for x in range(rect_a.x, rect_b.x + 1):
			if not dungeon.mark_dig(Vector2i(x, 8)):
				hits.append("下单失败 at (%d, 8)" % x)
		var after := _count_meshes(world)
		if after != before:
			hits.append("下单后 MeshInstance3D 数量变了:%d -> %d (不应新增任意几何)" % [before, after])

		# ---- 断言 B:选中状态已打进土块自己那组面 --------------------
		for x in range(rect_a.x, rect_b.x + 1):
			var cell := Vector2i(x, 8)
			var block: Node3D = dungeon.get("_blocks").get(cell)
			if block == null:
				hits.append("找不到土块 %s" % str(cell))
				continue
			var selected: Variant = _material_selected(block)
			if selected != true:
				hits.append("土块 %s 的材质 dig_selected 应为 true,实际 %s" % [str(cell), str(selected)])
		# 对照组:未下单的土块,dig_selected 必须是 false(不串块)
		var unselected_block: Node3D = dungeon.get("_blocks").get(Vector2i(0, 0))
		if unselected_block != null and _material_selected(unselected_block) != false:
			hits.append("未下单土块 (0,0) 的 dig_selected 应为 false")

		if hits.is_empty():
			print("诊断通过:下单零新增几何,选中状态在土块自身材质里(dig_selected=true)")
			quit(0)
			return true
		print("诊断失败:共面架构仍然存在")
		for h in hits:
			print("  -> ", h)
		quit(50)
		return true
	return false


static func _count_meshes(node: Node) -> int:
	## 整棵子树内所有 MeshInstance3D 的数量(渲染面总数)。
	var n := 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			n += 1
		for child in cur.get_children():
			stack.append(child)
	return n


static func _block_meshes(block: Node3D) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for child in block.get_children():
		if child is MeshInstance3D:
			result.append(child)
	return result


static func _material_selected(block: Node3D) -> Variant:
	## 土块所有 MeshInstance3D 的 material_override 必须是同一个
	## ShaderMaterial,且带同一个 dig_selected 参数。取任一 mesh 代表全块。
	for mesh in _block_meshes(block):
		var mat := mesh.material_override
		if mat == null:
			return null
		if mat is ShaderMaterial:
			var sm: ShaderMaterial = mat
			return sm.get_shader_parameter("dig_selected")
	return null