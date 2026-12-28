extends SceneTree
## 第4课 E2E:召唤小鬼 → 放入空地 → 下单 → 挖空(退出码断言)
## 阶段1:场景加载 + 开局无小鬼(玩家做主起点)
## 阶段2:spawn_imp 放空地成功、放土上被拒
## 阶段3:下单后 300 帧内两块格子全变空
## 阶段4(回归):选「召唤小鬼」工具后,空地点击仍出小鬼、土块点击仍下单

var world: Node3D
var dungeon: Node
var _frame := 0
var _dig_cells: Array[Vector2i] = []
var _interact_checked := false


func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")


func _process(delta: float) -> bool:
	# 注意:脚本若定义 _process,引擎会自动逐帧调用它(无需 super,_process 未被父类暴露为可 super 的虚函数)
	_frame += 1
	# 阶段1(第1帧):开局应无小鬼——玩家白手起家
	if _frame == 1:
		var imps: Array = dungeon.get("_imps") as Array
		if imps.size() != 0:
			quit(11)
			return true
		# 阶段2(同帧):空地可召唤、土上不可。
		# 注意:此帧刚加入世界,_process 立即执行,直接调命令不依赖渲染
		if not dungeon.spawn_imp(Vector2i(5, 5)):
			quit(21)
			return true
		if dungeon.spawn_imp(Vector2i(0, 0)):
			quit(22)
			return true
		# 阶段3:下两块紧邻空地的挖土单(空地 4..7,4..7,下单选外围土)
		if not dungeon.mark_dig(Vector2i(4, 3)):
			quit(31)
			return true
		if not dungeon.mark_dig(Vector2i(8, 5)):
			quit(32)
			return true
		_dig_cells = [Vector2i(4, 3), Vector2i(8, 5)]
		return false
	# 阶段4(回归):用户链路——选中「召唤小鬼」后,空地点击仍出小鬼、土块点击仍下单
	if _frame == 10:
		if _run_interact_regression():
			return true
		return false
	# 阶段5(回归):左键按住划土可批量下单(多格一次生成订单)
	if _frame == 12:
		if _run_stroke_regression():
			return true
		return false
	# 阶段6(回归):右键按住拖动应旋转视角(左/右键分工)
	if _frame == 14:
		if _run_camera_regression():
			return true
		return false
	# 阶段7:至多 1600 帧内,两块目标格都挖空。
	# (headless 无 vsync,帧率 150fps+,0.8s 挖土需约 150 帧;两块加移动,预算放宽到 1600)
	if _frame >= 2 and _frame <= 1600:
		var all_done := true
		for cell in _dig_cells:
			if dungeon.is_clear(cell) == false:
				all_done = false
				break
		if all_done:
			quit(0)
			return true
		return false
	quit(41)
	return true


## 回归:通过 ToolPanel 发信号模拟「选中召唤工具」,再用 World 完整鼠标链路
## 点空地(应出小鬼)、点土块(应下单挖土),二者都不该被工具抢占
func _run_interact_regression() -> bool:
	var world_node: Node3D = world
	var dungeon_node: Node = dungeon

	var tool_panel: CanvasLayer = world_node.get_node("ToolPanel")
	tool_panel.emit_signal("tool_selected", "imp")
	if world_node.get("_active_tool") != "imp":
		print("回归:选中工具失败")
		quit(51)
		return true

	var cam: Camera3D = world_node.get_viewport().get_camera_3d()
	var center_scr: Vector2 = cam.unproject_position(dungeon_node.cell_to_local(Vector2i(5, 5)))
	var imps_before: int = (dungeon_node.get("_imps") as Array).size()
	world_node._handle_click(center_scr)
	var imps_after: int = (dungeon_node.get("_imps") as Array).size()
	if imps_after != imps_before + 1:
		print("回归:选中工具后空地点击未出小鬼 (", imps_before, " -> ", imps_after, ")")
		quit(52)
		return true

	var dirt_world: Vector3 = dungeon_node.cell_to_local(Vector2i(0, 0))
	var dirt_scr: Vector2 = cam.unproject_position(dirt_world)
	var orders_before: int = (dungeon_node.get("_dig_orders") as Array).size()
	world_node._handle_click(dirt_scr)
	var orders_after: int = (dungeon_node.get("_dig_orders") as Array).size()
	if orders_after != orders_before + 1:
		print("回归:选中工具后土块点击未下单 (", orders_before, " -> ", orders_after, ")")
		quit(53)
		return true

	print("回归通过:空地出小鬼 + 土块照常下单")
	return false


## 回归:划土批量下单——模拟「左键按下 → 拖过一整排土 → 松开」,
## 断言一次拖动后 dig_orders 增加一整排(多格),验证多只小鬼可并行领活
func _run_stroke_regression() -> bool:
	var world_node: Node3D = world
	var dungeon_node: Node = dungeon

	var cam: Camera3D = world_node.get_viewport().get_camera_3d()
	var cells := [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)]
	var scrs: Array[Vector2] = []
	for c in cells:
		scrs.append(cam.unproject_position(dungeon_node.cell_to_local(c)))

	var orders_before: int = (dungeon_node.get("_dig_orders") as Array).size()

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = scrs[0]
	world_node._unhandled_input(press)

	for i in range(1, scrs.size()):
		var motion := InputEventMouseMotion.new()
		motion.position = scrs[i]
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		world_node._unhandled_input(motion)

	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = scrs[scrs.size() - 1]
	world_node._unhandled_input(release)

	var orders_after: int = (dungeon_node.get("_dig_orders") as Array).size()
	var gained := orders_after - orders_before
	if gained < cells.size():
		print("回归:划土未批量下单,期望 ", cells.size(), " 实际 ", gained)
		quit(54)
		return true
	print("回归通过:一次划土生成 ", gained, " 笔订单")
	return false


## 回归:右键按住拖动应旋转视角(DK2 手感:左键下单/划土,右键转视角)
## 模拟「右键按下不放 → 水平拖动 → 松手」,断言相机 yaw/pitch 发生变化
func _run_camera_regression() -> bool:
	var world_node: Node3D = world
	var cam: Camera3D = world_node.get_viewport().get_camera_3d()

	var yaw_before: float = cam.get("yaw")
	var pitch_before: float = cam.get("pitch")

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	cam._unhandled_input(press)

	for i in range(1, 6):
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(-8.0 * i, 2.0 * i)
		motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
		cam._unhandled_input(motion)

	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_RIGHT
	release.pressed = false
	cam._unhandled_input(release)

	var yaw_after: float = cam.get("yaw")
	var pitch_after: float = cam.get("pitch")
	if yaw_after == yaw_before and pitch_after == pitch_before:
		print("回归:右键拖动未旋转视角")
		quit(55)
		return true
	print("回归通过:右键拖动旋转视角 (yaw ", yaw_before, " -> ", yaw_after, ")")
	return false