extends SceneTree
## 第5课 E2E:框选批量挖土(退出码断言)
## 阶段1:选「框选挖土」工具 → 正向拉框 6x3 → 订单增量 == 矩形内 DIRT 格数
## 阶段2:反向拖同一个矩形(右下→左上)→ 归一化,订单增量一致
## 阶段3:再次框选同一区域 → mark_dig 幂等,订单不重复翻倍
## 场景复用:与第4课验收同场景顺次运行,避免场景间相互污染
## 注意:本脚本从 res://_lesson4_check.gd 顺延,不重复第4课断言(治理约定:课与课验收互不干扰)

var world: Node3D
var dungeon: Node
var _frame := 0


func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")


func _process(delta: float) -> bool:
	_frame += 1
	# 阶段1:第1帧先数出矩形(6..11, 0..2)内当前还是 DIRT 的格数作期望值;
	# 再选 box 工具、正向拉框,断言订单增量正好等于这个数。
	# 注意:这帧刚加入世界,还没发生过任何挖土/下单,期望值是纯 ground truth。
	if _frame == 1:
		var rect_a := Vector2i(6, 0)
		var rect_b := Vector2i(11, 2)
		var expect: int = _count_dirt(rect_a, rect_b)
		if expect <= 0:
			print("阶段1:矩形内没有 DIRT 格,测试无效")
			quit(11)
			return true

		var tool_panel: CanvasLayer = world.get_node("ToolPanel")
		tool_panel.emit_signal("tool_selected", "box")
		if world.get("_active_tool") != "box":
			print("阶段1:框选工具选中失败")
			quit(12)
			return true

		var before: int = (dungeon.get("_dig_orders") as Array).size()
		_drag_box(rect_a, rect_b)
		var gained: int = (dungeon.get("_dig_orders") as Array).size() - before
		if gained != expect:
			print("阶段1:框选下单数错误,期望 ", expect, " 实际 ", gained)
			quit(13)
			return true
		print("阶段1通过:框选 6x3 下单 ", gained, " 笔")
		return false
	# 阶段2:反向拖同一矩形(右下→左上),归一化后订单增量应与正向一致。
	if _frame == 8:
		var rect_a := Vector2i(6, 0)
		var rect_b := Vector2i(11, 2)
		var before: int = (dungeon.get("_dig_orders") as Array).size()
		_drag_box(rect_b, rect_a)   # 反向:从右下拖到左上
		var gained: int = (dungeon.get("_dig_orders") as Array).size() - before
		if gained != 0:
			print("阶段2:反向框选应全被幂等护盾挡掉,却新增 ", gained, " 单")
			quit(21)
			return true
		print("阶段2通过:反向拖框归一化,幂等护盾拦截重复订单")
		return false
	# 阶段3:再次框选,期望订单数不变(幂等,不重复下单)。
	if _frame == 16:
		var rect_a := Vector2i(6, 0)
		var rect_b := Vector2i(11, 2)
		var before: int = (dungeon.get("_dig_orders") as Array).size()
		_drag_box(rect_a, rect_b)
		var gained: int = (dungeon.get("_dig_orders") as Array).size() - before
		if gained != 0:
			print("阶段3:重复框选产生新订单,期望 0 实际 ", gained)
			quit(31)
			return true
		print("阶段3通过:重复框选幂等,订单数不变")
		return false
	# 阶段4:策略模式——默认策略=曼哈顿最近优先。
	# 故意先下远单 (8,7) 再下近单 (4,3):旧"数组顺序贪心"会拿第一张(远的),
	# 换成策略槽位后必须拿近的 (4,3) —— 一步区分新旧行为。
	if _frame == 24:
		if not dungeon.mark_dig(Vector2i(8, 7)):
			print("阶段4:远单下单失败")
			quit(41)
			return true
		if not dungeon.mark_dig(Vector2i(4, 3)):
			print("阶段4:近单下单失败")
			quit(42)
			return true
		var imp := Node3D.new()
		var job: Dictionary = dungeon.fetch_job(Vector2i(5, 5), imp)
		if job.is_empty() or job["order"] != Vector2i(4, 3):
			print("阶段4:默认策略应挑曼哈顿最近 (4,3),实际 ", job)
			quit(43)
			return true
		print("阶段4通过:默认策略是曼哈顿最近优先,先下的远单没抢到")
		return false
	# 阶段5:换策略 = 换表不换房。给公布牌换上"最远优先"策略,
	# 同一批订单、同一套世界规则,只换策略一行,行为立刻反转。
	if _frame == 26:
		dungeon.set_job_strategy(Callable(self, "_strategy_farthest"))
		var imp := Node3D.new()
		var job: Dictionary = dungeon.fetch_job(Vector2i(5, 5), imp)
		if job.is_empty() or job["order"] != Vector2i(8, 7):
			print("阶段5:换最远策略后应挑 (8,7),实际 ", job)
			quit(51)
			return true
		print("阶段5通过:换表不换房——同闸门同订单,换策略立即反转行为")
		return false
	# 阶段6:三道闸是铁律——封闭砖(无可站空地邻居)即使策略想要也拿不到。
	# 先让 (4,3) 与 (8,7) 的认领都刷满,且目前是"最远优先"策略:
	# 封闭砖 (3,3)/(5,2) 距顺手更远,若闸失效,策略必扑上去;
	# 若闸生效,它们永远进不了候选,fetch 只能空手而归 {}。
	if _frame == 28:
		if not dungeon.mark_dig(Vector2i(3, 3)):
			print("阶段6:封闭砖下单失败")
			quit(61)
			return true
		if not dungeon.mark_dig(Vector2i(5, 2)):
			print("阶段6:第二块封闭砖下单失败")
			quit(62)
			return true
		fetch_jobs(Vector2i(5, 5), 2)   # 刷满 (4,3) 与 (8,7) 的认领名额
		var empty_check: Dictionary = dungeon.fetch_job(Vector2i(5, 5), Node3D.new())
		if not empty_check.is_empty():
			print("阶段6:封闭砖应永远进不了候选,却领到了 ", empty_check)
			quit(63)
			return true
		print("阶段6通过:可达性闸铁律成立,策略再想要也拿不到封闭砖")
		return false
	# 阶段7:收尾成功。
	if _frame == 30:
		quit(0)
		return true
	return false


## 复数领单:用一个新假小鬼连领 n 次,把候选单的认领名额逐一刷满
func fetch_jobs(from: Vector2i, n: int) -> void:
	for i in n:
		dungeon.fetch_job(from, Node3D.new())


## 反策略:曼哈顿距离最远优先。签名与 Dungeon._strategy_nearest 完全一致,
## 因此能直接插进 Dungeon 公布牌——这就是 Callable 做策略槽位的价值。
func _strategy_farthest(from_cell: Vector2i, candidates: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = candidates[0]
	var best_dist := -1
	for card in candidates:
		var cell: Vector2i = card["cell"]
		var dist := absi(cell.x - from_cell.x) + absi(cell.y - from_cell.y)
		if dist > best_dist:
			best_dist = dist
			best = card
	return best


func _count_dirt(a: Vector2i, b: Vector2i) -> int:
	var grid: PackedInt32Array = dungeon.get("_grid")
	var dirts := 0
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			if grid[y * dungeon.get("GRID") + x] == dungeon.get("DIRT"):
				dirts += 1
	return dirts


## 模拟「选中框选工具后,左键按住从 start 拖到 end 松开」的全链路鼠标事件
func _drag_box(start: Vector2i, end: Vector2i) -> void:
	var cam: Camera3D = world.get_viewport().get_camera_3d()
	var start_scr: Vector2 = cam.unproject_position(dungeon.cell_to_local(start))
	var end_scr: Vector2 = cam.unproject_position(dungeon.cell_to_local(end))

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start_scr
	world._unhandled_input(press)

	var motion := InputEventMouseMotion.new()
	motion.position = end_scr
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	world._unhandled_input(motion)

	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = end_scr
	world._unhandled_input(release)