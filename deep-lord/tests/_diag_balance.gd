extends SceneTree
## 临时诊断:挖/铺 认领配比(PAVE_DIG_RATIO 分流平衡,2026-12-29)
## 放 6 只小鬼啃 12 块土(两排),自动铺地会跟上。全程采样每帧的:
##   digging = 土单认领总数, paving = 铺单认领总数
## 为什么是两排:配额 = int(digging / PAVE_DIG_RATIO),digging 撑不到 3 配额恒为 0,
## 铺地永远不会被放行——6 单的小场景根本考不到分流规则。第二排(z=9)初始被第一排
## 土块挡着(可达闸只认 EMPTY),挖空一格才解锁一格,天然形成"挖土流水线",
## 让 digging 长期维持在配额线之上。
## 通过标准:
##   1. 出现过"挖铺并行"的帧(证明不是纯挖优先或纯铺独占)
##   2. 反超不得**连续**超过 1 帧(单帧空档合法:挖单刚收工→下一帧才领新单、
##      或空闲鬼被"宝优先"拉去背宝——背宝的鬼不在 dig/pave 账上,不是"铺反超挖";
##      连续 ≥2 帧才算"长期明显反超")
##   3. 所有土最终挖空且全部落地为领地
## 任一失败 quit(非0),全部通过 quit(0)。

const DIG_CELLS := [
	Vector2i(4, 8), Vector2i(5, 8), Vector2i(6, 8),
	Vector2i(7, 8), Vector2i(8, 8), Vector2i(9, 8),
	Vector2i(4, 9), Vector2i(5, 9), Vector2i(6, 9),
	Vector2i(7, 9), Vector2i(8, 9), Vector2i(9, 9),
]
const CELL_TOTAL := 12

var world: Node3D
var dungeon: Node
var _frame := 0
var _seen_parallel := false
var _ratio_violation := 0     # 反超总帧数(只作记录,不判生死)
var _violation_streak := 0    # 当前连续反超帧数
var _max_streak := 0          # 最长连续反超帧数(判生死:>1 才失败)

func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		# 第 1 帧:跨出生房右墙下两排 12 单挖土,召 6 只小鬼
		for cell in DIG_CELLS:
			if not dungeon.mark_dig(cell):
				print("[下单] mark_dig(%s) 失败" % cell)
				quit(31)
				return true
		for i in range(6):
			if not dungeon.spawn_imp(Vector2i(5, 5)):
				print("[召唤] spawn_imp 失败 #%d" % i)
				quit(32)
				return true
		print("[开局] 12 土单(两排)+ 6 鬼,开始观察挖铺配比")
		return false
	# ── 每帧采样 ──
	if _frame > 12000:
		print("[超时] 12000 帧未完成:挖空=%d/%d 铺好=%d/%d"
				% [_cleared_count(), CELL_TOTAL, _paved_count(), CELL_TOTAL])
		quit(33)
		return true
	var digging := _claimed_total(_dig_orders())
	var paving := _claimed_total(_pave_orders())
	if digging > 0 and paving > 0:
		_seen_parallel = true
	# 配比反超判定:只要"当下有可领的挖单"且仍有地块没挖空,铺的认领数就必须
	# 不多于挖的认领数——「挖的小鬼 > 铺的小鬼」。
	# 两个豁免:
	#   · 全部挖空后的"铺军尾补"阶段(那本来就是收尾清活);
	#   · 当下没有可领挖单时(剩下的土被没挖空的土挡着,可达闸不放行),
	#     空闲鬼去铺地是正确行为,不算反超——挖单一解锁就会立刻回到挖。
	var clearing := _cleared_count()
	var dig_cand: int = (dungeon.call("_collect_dig_candidates") as Array).size()
	if clearing < CELL_TOTAL and dig_cand > 0 and paving > digging:
		_ratio_violation += 1
		_violation_streak += 1
		_max_streak = maxi(_max_streak, _violation_streak)
		if _ratio_violation <= 12:
			print("[反超] 帧%d 挖空=%d digging=%d paving=%d 可领挖单=%d (连续 %d 帧)"
					% [_frame, clearing, digging, paving, dig_cand, _violation_streak])
	else:
		_violation_streak = 0
	# 结束:全部挖空 + 全部落地 + 无在途订单
	if _cleared_count() == CELL_TOTAL and _paved_count() == CELL_TOTAL \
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
	print("反超总帧数          : %d (只作记录)" % _ratio_violation)
	print("最长连续反超帧数    : %d (允许 ≤1 帧:收工→下一帧领单/宝优先占用的单帧空档)" % _max_streak)
	print("%d 格全部挖空        : true" % CELL_TOTAL)
	print("%d 格全部落地        : true" % CELL_TOTAL)
	if not _seen_parallel:
		print("验收失败:挖铺从不同时进行(调度退化成单工)")
		quit(41)
		return true
	if _max_streak > 1:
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
	for cell in DIG_CELLS:
		if dungeon.is_clear(cell):
			n += 1
	return n

func _paved_count() -> int:
	var n := 0
	for cell in DIG_CELLS:
		if dungeon.is_paved(cell):
			n += 1
	return n