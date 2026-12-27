extends SceneTree
## 诊断:4 只小鬼 + 4 块不同土,统计"同一帧处于挖土的鬼数峰值"
## 若峰值 >= 2,证明多鬼并行挖土成立;若恒为 1,说明挖土被串行化了
## 场景编排让每只鬼的订单都紧贴其出生点,排除"赶路时间差"的干扰

var world: Node3D
var dungeon: Node
var _frame := 0
var _peak_digging := 0
var _peak_frame := -1
var _done := false
var _prev_pos := {}   # imp instance_id -> Vector3
var _wall_walk := false
var _diag_move := false
var _hist := {}       # imp instance_id -> {slant,n} 斜帧统计
const _WINDOW := 40   # 判定窗口:统计最近40帧
const _SLANT_RATIO := 0.5  # 窗口内斜帧占比过半 = 斜线

# 选 4 块外围土,每块的正邻居都落在中心空房(4..7,4..7)内
var _orders: Array[Vector2i] = [
	Vector2i(3, 4), Vector2i(8, 4), Vector2i(4, 3), Vector2i(4, 8),
]
# 4 个出生点,同样紧贴空房,保证走到各自订单的距离最短
var _spawns: Array[Vector2i] = [
	Vector2i(4, 4), Vector2i(7, 4), Vector2i(4, 5), Vector2i(5, 5),
]


func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")


func _process(delta: float) -> bool:
	if _done:
		return true
	_frame += 1
	if _frame == 1:
		for i in _orders.size():
			if not dungeon.mark_dig(_orders[i]):
				print("下单失败:", _orders[i])
				quit(1)
				_done = true
				return true
		for i in _spawns.size():
			if not dungeon.spawn_imp(_spawns[i]):
				print("召唤失败:", _spawns[i])
				quit(2)
				_done = true
				return true
		print("第1帧:下单x4/召唤x4")
		return false
	if _frame >= 2 and _frame <= 1600:
		var digging := 0
		var busy := 0
		var imps: Array = dungeon.get("_imps")
		var parts: PackedStringArray = []

		for imp in imps:
			var id: int = imp.get_instance_id()
			var pos_now: Vector3 = imp.global_position
			var pos_before: Vector3 = _prev_pos.get(id, pos_now)
			# 站位守卫:身体必须总落在空地,一进土块即穿墙
			if not dungeon.is_clear(dungeon.world_to_cell(pos_now)):
				_wall_walk = true
			# 走位守卫:统计最近窗口内的"斜帧"占比
			# 真斜线(跨格直线飞)每帧位移都带双轴分量,斜帧占比接近100%;
			# 合法格子转角只有孤零零1帧双轴混动,在高帧率下占比趋近0,天然可分
			var h = _hist.get(id)
			if h == null:
				h = {"slant": 0, "n": 0}
				_hist[id] = h
			var d := pos_now - pos_before
			if d.length() > 0.005:
				if minf(absf(d.x), absf(d.z)) > maxf(absf(d.x), absf(d.z)) * 0.25:
					h["slant"] += 1
			h["n"] += 1
			if h["n"] >= _WINDOW:
				if h["slant"] > h["n"] * _SLANT_RATIO:
					_diag_move = true
				h["slant"] = 0
				h["n"] = 0
			_prev_pos[id] = pos_now

			if imp.get("_dig_block") != null:
				digging += 1
			if imp.get("_busy"):
				busy += 1
			parts.append("%s[%s]busy=%s" % [
				imp.get("_current_cell"),
				imp.get("_order_cell"),
				str(imp.get("_busy")),
			])
		if digging > _peak_digging:
			_peak_digging = digging
			_peak_frame = _frame
			print("  ^ 第%d帧:同时挖 %d 只 | 状态 %s" % [_frame, digging, " | ".join(parts)])
		if _wall_walk or _diag_move:
			print("失败:小鬼穿墙或斜线走位 wall=%s diag=%s" % [_wall_walk, _diag_move])
			for imp in imps:
				var pc: Vector2i = dungeon.world_to_cell(imp.global_position)
				print("   幽灵 id=%d pos=%s cell=%s clear=%s 挖=%s" % [
					imp.get_instance_id(),
					str(imp.global_position),
					str(pc),
					dungeon.is_clear(pc),
					imp.get("_dig_block") != null,
				])
			quit(5)
			_done = true
			return true
		if _orders.all(func(c: Vector2i) -> bool: return dungeon.is_clear(c)):
			print("全部挖空 | 同时挖峰值=%d (第%d帧)" % [_peak_digging, _peak_frame])
			if _peak_digging < 2:
				print("结论:未出现并联现象")
				quit(3)
				_done = true
				return true
			print("结论:多只小鬼在同一帧并行挖土 —— 并行成立")
			quit(0)
			_done = true
			return true
		return false
	if _wall_walk or _diag_move:
		print("失败:小鬼穿墙或斜线走位")
		quit(5)
		_done = true
		return true
	print("超时 | 同时挖峰值=%d" % _peak_digging)
	quit(4)
	_done = true
	return true