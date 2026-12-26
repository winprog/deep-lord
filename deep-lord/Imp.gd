extends Node3D
## 小鬼(Imp):地牢里干活的工人。
## 一只小鬼 = 一份共用代码(本脚本)+ 一份独有数据(下面的 var)。
## 本文件只补注释、不改逻辑,目标是让你能一句句读懂。
##
## 小鬼的一生(状态机):
##   [待命] idle    没活干,每帧尝试向地牢领单(_try_take_job)
##   [赶路] moving  已领单,沿 BFS 路一步步走(_move_along_path)
##   [挖土] digging 到了土块边,挥铲倒计时,土块渐缩(_tick_dig)
## 判断当前处于哪个状态的依据,只有两个变量:
##   _busy(_busy=true 表示在赶路或挖土) 和 _dig_block(在挖哪块土)。

const SPEED := 3.0
const POWER := 1.0    # 每秒能啃掉多少土方量(效率)。将来等级/能力改这里,一块土耗时=WORK/POWER

var dungeon                            # 指向地牢(Dungeon)的引用,管订单/网格/寻路
var _current_cell := Vector2i(-1, -1)  # 【数据私有】我这只鬼站在哪一格
var _path: Array[Vector2i] = []        # 【数据私有】我要走的路线(一串格子坐标)
var _step := 0                         # 【数据私有】路线里我走到第几步了
var _order_cell := Vector2i(-1, -1)    # 【数据私有】我领的订单是哪一格土
var _busy := false                     # 【数据私有】我是不是已经有活干了
var _dig_block: Node3D                 # 【数据私有】我正在挖的那块 3D 土
var _dig_work := 0.0                   # 【数据私有】这块土还剩多少工作量(土方,不是秒)
var _dig_total_work := 1.0             # 【数据私有】开工时这块土的总工作量,用来算缩地块进度


func _ready() -> void:
	# 兜底:万一场景里没手动连 dungeon,就从父节点(Dungeon)自己推出
	if dungeon == null:
		dungeon = get_parent()


func set_cell(cell: Vector2i) -> void:
	# 出生时由地牢调用:告诉你站在这格,往后就用它做领单的起点
	_current_cell = cell


func _process(delta: float) -> void:
	# 每帧的状态机分派。优先级:挖土 > 赶路 > 待命。
	# 注意:代码三只小鬼共用,但走哪条分支由【当前这只】自己的状态决定。
	if _dig_block != null:
		_tick_dig(delta)          # 举着铲 → 按"挖土"逻辑走
		return
	if _busy:
		_move_along_path(delta)   # 有单但没到 → 按"赶路"逻辑走
		return
	_try_take_job()               # 空手且闲着 → 按"待命"逻辑走(尝试领单)


func _try_take_job() -> void:
	# 【站位同步】先用手脚实测:我 3D 身体现在究竟占着哪一格,再拿它去领单。
	# 绝不拿旧账(出生格/上一单格)充数——撕单或收工后,身体所在格和账本可能已脱钩,
	# 若用旧账去寻路,新路起点是天各一方的老家,走起来就是斜线切墙(穿墙)。
	_current_cell = dungeon.world_to_cell(position)
	# 向地牢领一张单。地牢返回 {order: 要挖的格子, path: 去那的路}。
	# 领单时会把自己登记进公告板的认领名单(第二参数 self)。
	# 领不到就返回空字典 {}，原地继续等着,下帧再来问。
	var job: Dictionary = dungeon.fetch_job(_current_cell, self)
	if job.is_empty():
		return
	_order_cell = job["order"]   # 记下要去挖哪一格
	_path = job["path"]          # 抄下路线
	_step = 0                    # 从路线第 0 步起步
	_busy = true                 # 把自己标记成"有活干了"


func _move_along_path(delta: float) -> void:
	if _step >= _path.size():
		# 路线全走完 → 到土块边上了,开工挖。
		_start_dig()
		return
	var target: Vector3 = dungeon.cell_to_local(_path[_step])  # 本步目标的世界坐标
	position = position.move_toward(target, SPEED * delta)     # 朝目标挪一点
	if position.distance_to(target) < 0.05:                    # 挪到位了(够近)吗?
		_step += 1                                             # 到位就走下一步


func _start_dig() -> void:
	# 懒查询(无上帝视角):走到土跟前才确认土还在不在。
	# 若已被别的鬼挖空(公告板 CAP=2,两鬼可能共认领一单)→ 这单作废,回待命重领。
	var block: Node3D = dungeon.get_block_at(_order_cell)
	if block == null:
		_busy = false    # 撕单:我不忙了,下帧回待命领下一单
		return
	_dig_total_work = dungeon.DIRT_WORK   # 地牢说这块土有多少量
	_dig_work = _dig_total_work           # 还剩的工作量 = 总量(还没挖)
	_dig_block = block


func _tick_dig(delta: float) -> void:
	# 竞态守卫(公告板 CAP=2 的边角):两鬼共挖一块土,
	# 先到者 dig_at 把土块回收,我这边的 _dig_block 就变成"已释放引用"。
	# is_instance_valid()=false → 土没了,这单作废,回待命领下一单(任务级容错)。
	if not is_instance_valid(_dig_block):
		_dig_block = null
		_busy = false
		return
	# 挖掘过程:每帧用自己的效率 POWER 去啃土的工作量,量归零就收工。
	# POWER=1 → 每秒吃掉1份土;POWER=2 → 每秒吃2份,耗时减半。能力差异都从这里进。
	_dig_work -= POWER * delta
	if _dig_work <= 0.0:
		_finish_job()           # 土方啃完了,收工
		return
	var shrink: float = 1.0 - _dig_work / _dig_total_work  # 进度比 0→1
	_dig_block.scale = Vector3.ONE * (1.0 - shrink)  # 土块 1→0 渐渐变小


func _finish_job() -> void:
	# 收工:松开土块引用,并请地牢执行"挖空"这一步权威动作。
	# dig_at 幂等:格子若不是"待挖"态,调用它也不会出事。
	if _dig_block:
		_dig_block.scale = Vector3.ONE
		_dig_block = null
	dungeon.dig_at(_order_cell)   # 地牢删方块、藏黄罩、格子变 EMPTY
	_current_cell = dungeon.world_to_cell(position)  # 账本跟着脚走:记真实站位,不自欺
	_busy = false                 # 我不忙了 → 下帧回到待命,继续领单