extends SceneTree
## 临时诊断:挖/铺 认领配比(PAVE_DIG_RATIO 分流平衡,2026-12-29)
## 放 6 只小鬼啃 6 块土,自动铺地会跟上。全程采样每帧的:
##   digging = 土单认领总数, paving = 铺单认领总数
## 通过标准:
##   1. 出现过"挖铺并行"的帧(证明不是纯挖优先或纯铺独占)
##   2. 每一帧 paving 都不明显反超 digging(留 1 个人头给释放/收尾瞬时抖动)
##   3. 所有土最终挖空且全部落地为领地
## 任一失败 quit(非0),全部通过 quit(0)。

var world: Node3D
var dungeon: Node
var _frame := 0
var _seen_parallel := false
var _ratio_violation := 0

func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		# 第 1 帧:跨出生房右墙下 6 单挖土,召 6 只小鬼
		for i in range(6):
			var cell := Vector2i(4 + i, 8)   # (4,8)..(9,8),紧邻出生房(4..7,4..7)
			if not dungeon.mark_dig(cell):
				print("[下单] mark_dig(%s) 失败" % cell)
				quit(31)
				return true
		for i in range(6):
			if not dungeon.spawn_imp(Vector2i(5, 5)):
				print("[召唤] spawn_imp 失败 #%d" % i)
				quit(32)
				return true
		print("[开局] 6 土单 + 6 鬼,开始观察挖铺配比")
		return false
	# ── 每帧采样 ──
	if _frame > 4000:
		print("[超时] 4000 帧未完成:挖空=%d/6 铺好=%d/6"
				% [_cleared_count(), _paved_count()])
		quit(33)
		return true
	var digging := _claimed_total(_dig_orders())
	var paving := _claimed_total(_pave_orders())
	if digging > 0 and paving > 0:
		_seen_parallel = true
	# 配比反超判定:只要仍有地块没挖空(挖活还在进行中),铺的认领数就必须
	# 不多于挖的认领数——「挖的小鬼 > 铺的小鬼」。
	# 全部挖空后的"铺军尾补"阶段不受此限(那本来就是收尾清活)。
	var clearing := _cleared_count()
	if clearing < 6 and paving > digging:
		_ratio_violation += 1
		if _ratio_violation <= 12:
			print("[反超] 帧%d 挖空=%d digging=%d paving=%d" % [_frame, clearing, digging, paving])
	# 结束:全部挖空 + 全部落地 + 无在途订单
	if _cleared_count() == 6 and _paved_count() == 6 \
			and _dig_orders().is_empty() and _pave_orders().is_empty():
		return _conclude()

	return false

func _conclude() -> bool:
	var digging := 0
	var paving := 0
	# 再补一帧采样,顺便留记录
	digging = _claimed_total(_dig_orders())
	paving = _claimed_total(_pave_orders())
	print("===== 挖铺配比验收 =====")
	print("见过挖铺并行帧      : %s" % _seen_parallel)
	print("配比反超违规帧数    : %d" % _ratio_violation)
	print("6 格全部挖空        : true")
	print("6 格全部落地        : true")
	if not _seen_parallel:
		print("验收失败:挖铺从不同时进行(调度退化成单工)")
		quit(41)
		return true
	if _ratio_violation > 0:
		print("验收失败:铺的小鬼存在长期明显反超挖的小鬼")
		quit(42)
		return true
	print("验收通过:挖的始终多于铺的,铺跟在挖的进度后面")
	quit(0)
	return true

func _dig_orders() -> Array:
	return dungeon.get("_dig_orders")

func _pave_orders() -> Array:
	return dungeon.get("_pave_orders")

func _claimed_total(orders: Array) -> int:
	var total := 0
	for order in orders:
		total += (order["claimed_by"] as Array).size()
	return total

func _cleared_count() -> int:
	var n := 0
	for i in range(6):
		if dungeon.is_clear(Vector2i(4 + i, 8)):
			n += 1
	return n

func _paved_count() -> int:
	var n := 0
	for i in range(6):
		if dungeon.is_paved(Vector2i(4 + i, 8)):
			n += 1
	return n