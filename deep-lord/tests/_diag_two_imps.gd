extends SceneTree
## 验收:2 只小鬼 + 选中 1 块土(DK2 下小块命令的场景)
## 关注点:公告板认领改造后,第 2 只必须有过动作(位移/忙碌/挖)
## 逐帧采样两只小鬼的位置与状态,累计"位移"与"挖"的证据

var world: Node3D
var dungeon: Node
var _frame := 0
var _done := false
var _prev_pos := {}   # imp instance_id -> Vector3

var _first_working := false     # 第1只出现过挖状态
var _second_move := false       # 第2只出现过位移
var _second_working := false    # 第2只出现过挖状态
var _second_busy := false       # 第2只进入过 busy(哪怕未挖)
var _wall_walk := false         # 出现过身体压进土块(穿墙)
var _diag_move := false         # 出现过斜线走位
var _hist := {}                 # imp instance_id -> {slant,n} 斜帧统计
const _WINDOW := 40
const _SLANT_RATIO := 0.5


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
		if not dungeon.mark_dig(Vector2i(3, 4)):
			print("下单失败")
			quit(1)
			_done = true
			return true
		if not dungeon.spawn_imp(Vector2i(4, 5)):
			print("召唤1失败")
			quit(2)
			_done = true
			return true
		if not dungeon.spawn_imp(Vector2i(5, 5)):
			print("召唤2失败")
			quit(3)
			_done = true
			return true
		print("第1帧:下单(3,4)x1 召唤x2(主角:4,5 / 配角:5,5)")
		return false

	if _frame >= 2 and _frame <= 200:
		var imps: Array = dungeon.get("_imps")
		var parts: PackedStringArray = []

		for i in imps.size():
			var imp: Node3D = imps[i]
			var id: int = imp.get_instance_id()
			var pos_before: Vector3 = _prev_pos.get(id, imp.global_position)
			var pos_now: Vector3 = imp.global_position
			var moving: bool = pos_before.distance_to(pos_now) > 0.001
			var digging: bool = imp.get("_dig_block") != null
			var busy: bool = imp.get("_busy")
			var order: Vector2i = imp.get("_order_cell")

			# 【站位守卫】身体所在格必须是空地:0.4 阈值防寻路终点贴边抖动误报
			if not dungeon.is_clear(dungeon.world_to_cell(pos_now)):
				_wall_walk = true
			# 【走位守卫】斜帧占比过半数 = 斜线;转角孤斜1帧不足为凭
			var h = _hist.get(id)
			if h == null:
				h = {"slant": 0, "n": 0}
				_hist[id] = h
			var dd := pos_now - pos_before
			if dd.length() > 0.005:
				if minf(absf(dd.x), absf(dd.z)) > maxf(absf(dd.x), absf(dd.z)) * 0.25:
					h["slant"] += 1
			h["n"] += 1
			if h["n"] >= _WINDOW:
				if h["slant"] > h["n"] * _SLANT_RATIO:
					_diag_move = true
				h["slant"] = 0
				h["n"] = 0

			if i == 0:
				if digging or busy:
					_first_working = true
				parts.append("鬼1 pos=%s %s%s%s" % [
					str(pos_now.round()),
					"busy" if busy else "idle",
					"/挖" if digging else "",
					"->" + str(order) if order != Vector2i(-1, -1) else "",
				])
			else:
				if moving:
					_second_move = true
				if digging:
					_second_working = true
				if busy:
					_second_busy = true
				parts.append("鬼2 pos=%s %s%s%s" % [
					str(pos_now.round()),
					"busy" if busy else "idle",
					"/挖" if digging else "",
					"->" + str(order) if order != Vector2i(-1, -1) else "",
				])
			_prev_pos[id] = pos_now

		if _frame % 6 == 0:
			print("第%d帧 | %s" % [_frame, " | ".join(parts)])

		if dungeon.is_clear(Vector2i(3, 4)):
			_finish()
			return true
		return false

	print("200帧内未挖空")
	_finish()
	return true


func _finish() -> void:
	print("===== 验收结果 =====")
	print("第1只小鬼出现过忙碌/挖 : ", _first_working)
	print("第2只小鬼出现过位移   : ", _second_move)
	print("第2只小鬼出现过挖状态 : ", _second_working)
	print("第2只小鬼进入过 busy  : ", _second_busy)
	print("穿过土块(穿墙)       : ", _wall_walk)
	print("斜线走位            : ", _diag_move)
	if _wall_walk or _diag_move:
		print("验收失败:小鬼出现穿墙或斜线走位 —— 站位账本与身体脱钩")
		quit(13)
	elif not _first_working:
		print("验收失败:第1只没开工,场景异常")
		quit(12)
	elif _second_move or _second_working or _second_busy:
		print("验收通过:第2只小鬼有过动作 —— 公告板认领生效,原'鬼2全程静止'根因已修复")
		quit(0)
	else:
		print("验收失败:第1只干活时第2只呆立原地,公告板认领未生效")
		quit(10)
	_done = true