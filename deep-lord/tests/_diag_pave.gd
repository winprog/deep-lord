extends SceneTree
## 临时诊断:铺地板全链路反馈回路(2026-12-28 用户报"没有铺地板")
## 完全按玩家操作链路驱动,每一站用 print 输出留痕:
##   A 挖空(4,3) → B 选铺地板工具 → C 点击空地 → D 订单出现 & 提示色亮
##   → E 小鬼走过来施工 → F 落地 _paved 成立 & 石板色定格 → G 围墙规则
## 任何一环失败 quit(非0),全链路通过 quit(0)。

var world: Node3D
var dungeon: Node
var _frame := 0
var _pave_cell := Vector2i(4, 3)      # 紧邻出生房(4,4)的土:挖空后唯一候选
var _step := "dig_wait"               # 阶段机:dig_wait → select → click → pave_wait → walls

func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")

func _process(delta: float) -> bool:
	_frame += 1
	match _step:
		"dig_wait":
			# 第1帧:下一块紧邻出生房的土,召唤一只小鬼,进入等待挖空
			if _frame == 1:
				if not dungeon.mark_dig(_pave_cell):
					print("[A] 挖土下单失败:预期能下 (4,3)")
					quit(21)
					return true
				if not dungeon.spawn_imp(Vector2i(5, 5)):
					print("[A] 小鬼召唤失败")
					quit(22)
					return true
				print("[A] mark_dig(4,3) + spawn_imp(5,5) 完成,等待挖空")
				return false
			if _frame > 2400:
				print("[A] 超时:土(4,3) 未挖空")
				quit(23)
				return true
			if dungeon.is_clear(_pave_cell) and (dungeon.get("_dig_orders") as Array).is_empty():
				print("[A] 挖空完成,进入 B 选工具")
				_step = "select"
			return false
		"select":
			# B 模拟玩家点「铺领地板」按钮:工具面板发信号
			var tool_panel: CanvasLayer = world.get_node("ToolPanel")
			tool_panel.emit_signal("tool_selected", "pave")
			if world.get("_active_tool") != "pave":
				print("[B] 工具切换失败,_active_tool=", world.get("_active_tool"))
				quit(31)
				return true
			print("[B] 铺领地板工具已选中,进入 C 点击空地")
			_step = "click"
			return false
		"click":
			# C 玩家视角点击:把格子世界坐标投回屏幕,走 _handle_click 完整鼠标链路
			var cam: Camera3D = world.get_viewport().get_camera_3d()
			var scr: Vector2 = cam.unproject_position(dungeon.cell_to_local(_pave_cell))
			world._handle_click(scr)
			var orders: Array = dungeon.get("_pave_orders") as Array
			if orders.size() != 1:
				print("[C] 点击后铺地订单数=", orders.size(), " 期望 1")
				quit(41)
				return true
			var order: Dictionary = orders[0]
			if order["cell"] != _pave_cell:
				print("[C] 订单目标错:期望 ", _pave_cell, " 实际 ", order["cell"])
				quit(42)
				return true
			print("[C] 铺地订单已生成:cell=", order["cell"], " work=", order["work"])
			_step = "hint"
			return false
		"hint":
			# D 断言该格地板已是提示色(下单即亮,不等小鬼)
			var tint := _floor_tint()
			if tint != dungeon.PAVE_HINT_TINT:
				print("[D] 提示色未亮!albedo=", tint, " 期望 ", dungeon.PAVE_HINT_TINT)
				quit(51)
				return true
			print("[D] 提示色已亮(排队等铺),进入 E 等待小鬼施工")
			_step = "pave_wait"
			return false
		"pave_wait":
			if _frame > 2400:
				print("[E] 超时:铺地未落地,is_paved=", dungeon.is_paved(_pave_cell))
				quit(61)
				return true
			if dungeon.is_paved(_pave_cell) and (dungeon.get("_pave_orders") as Array).is_empty():
				print("[E] 小鬼施工完毕,格子落地为领地")
				_step = "stone"
			# 施工期间输出一秒进度色,便于看渐变是否在走
			if dungeon.is_paved(_pave_cell) == false:
				var cur := _floor_tint()
				if cur == dungeon.PAVE_HINT_TINT:
					print("[E] 帧", _frame, " 仍在排队色(小鬼还没到位或被墙挡住?)")
			return false
		"stone":
			# F 落地后断言石板色定格(不是提示色、不是野地色)
			var tint := _floor_tint()
			if tint != dungeon.PAVED_TINT:
				print("[F] 落地后颜色错:albedo=", tint, " 期望 ", dungeon.PAVED_TINT)
				quit(71)
				return true
			print("[F] 石板色定格:领地 = 蓝灰石板,与野地色阶分明")
			_step = "walls"
			return false
		"walls":
			# G 围墙规则:出生房已归主(再铺被拒)+ 土块不可铺 + 隔两格的空地不可铺
			if dungeon.pave(Vector2i(5, 5)):
				print("[G] 已归主格(5,5)还能再铺?围墙失效")
				quit(81)
				return true
			if dungeon.pave(Vector2i(5, 3)):
				print("[G] 未挖空的土(5,3)还能铺?状态闸失效")
				quit(82)
				return true
			# 挖空 (6,2):四邻全是土,无一块领地 → 必须拒单
			if not dungeon.mark_dig(Vector2i(6, 2)):
				print("[G] 预埋(6,2)挖土单失败")
				quit(83)
				return true
			dungeon.dig_at(Vector2i(6, 2))                # 直接落空地做隔离候选
			if dungeon.pave(Vector2i(6, 2)):
				print("[G] 隔空圈地成立!(6,2)四邻无领地却能铺")
				quit(84)
				return true
			print("[G] 三道围墙全部拦住:已归主/未挖空/不邻领地 — 铺地不可隔空圈地")
			print("===== 铺地板全链路反馈回路通过 =====")
			quit(0)
			return true
	return false


## 读 _pave_cell 当前地板材质的 albedo 色,与常量直接比较
func _floor_tint() -> Color:
	var floors: Dictionary = dungeon.get("_floors")
	var floor_node: Node3D = floors[_pave_cell]
	var mat: BaseMaterial3D = floor_node.material_override as BaseMaterial3D
	if mat == null:
		return Color(-1, -1, -1)
	return mat.albedo_color