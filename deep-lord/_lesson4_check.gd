extends SceneTree
## 第4课 E2E:召唤小鬼 → 放入空地 → 下单 → 挖空(退出码断言)
## 阶段1:场景加载 + 开局无小鬼(玩家做主起点)
## 阶段2:spawn_imp 放空地成功、放土上被拒
## 阶段3:下单后 300 帧内两块格子全变空

var world: Node3D
var dungeon: Node
var _frame := 0
var _dig_cells: Array[Vector2i] = []


func _initialize() -> void:
	var packed: PackedScene = load("res://World.tscn")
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
	# 阶段4:至多 1600 帧内,两块目标格都挖空。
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