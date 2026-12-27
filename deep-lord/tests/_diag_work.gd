extends SceneTree
## 诊断:3 只小鬼 + 3 个订单,看它们是否在同一帧并行开工
## 输出每帧:每只鬼的状态(busy?目标订单?正在挖?)

var world: Node3D
var dungeon: Node
var _frame := 0
var _done := false
var _cleared_flags := [false, false, false]
var _reported := false
var _sum_delta := 0.0
var _frame_delta := 0.0


func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")


func _process(delta: float) -> bool:
	if _done:
		return true
	_frame += 1
	_frame_delta = delta
	if _frame == 1:
		dungeon.mark_dig(Vector2i(4, 3))   # 房间上方一排
		dungeon.mark_dig(Vector2i(5, 3))
		dungeon.mark_dig(Vector2i(6, 3))
		dungeon.spawn_imp(Vector2i(4, 5))
		dungeon.spawn_imp(Vector2i(5, 5))
		dungeon.spawn_imp(Vector2i(6, 5))
		print("第1帧:下单x3,召唤x3")
		return false
	if _frame >= 2 and _frame <= 1600:
		for i in range(_cleared_flags.size()):
			var cell := Vector2i(4 + i, 3)
			if not _cleared_flags[i] and dungeon.is_clear(cell):
				_cleared_flags[i] = true
				print("第%d帧 | 土(%d,3) 挖空" % [_frame, 4 + i])
			if _cleared_flags[i] and _all_cleared() and _reported == false:
				_reported = true
				var imps: Array = dungeon.get("_imps")
				var line := "全部挖空 | "
				for imp in imps:
					line += "%s busy=%s " % [imp.name, imp.get("_busy")]
				print(line)
				print("TIME: 平均每帧 delta=", _sum_delta / _frame)
				quit(0)
				return true
		_sum_delta += _frame_delta
		return false
	if _frame >= 250:
		print("超时:还剩土块 = ", 3 - _count_cleared(), " 剩余订单 = ", (dungeon.get("_dig_orders") as Array).size())
		quit(1)
		_done = true
		return true
	return false


func _count_cleared() -> int:
	var c := 0
	for i in 3:
		var cell := Vector2i(4 + i, 3)
		if dungeon.is_clear(cell):
			c += 1
	return c


func _all_cleared() -> bool:
	return _count_cleared() == 3