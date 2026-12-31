extends Node3D

const GRID := 20           # 地图边长:12→20 放大,领地扩张有了施展空间
const DIRT := 1
const QUEUED := 2
const EMPTY := 0

const DIRT_WORK := 1.0   # 一块土的总工作量(土的量,与小鬼能力无关)
const PAVE_WORK := 1.0   # 一块领地板的总工作量(与土同量级;铺地=小鬼闲时自动行为)
const CLAIM_CAP := 2     # 同一块土最多被几只小鬼认领(公告板"认领闸门",同单认领总量上限)
const PAVE_CAP := 1      # 同一格领地板最多几只小鬼认领(一格只需一只,防两鬼叠站)
## 挖:铺 认领分流比。取单时不是"挖单没抢空就别去铺",而是按配额动态分流:
## 当前已认领土单的小鬼数 ÷ PAVE_DIG_RATIO = 本批允许去铺的最多人数。
## 挖的配额永远多于铺的——铺的小鬼像影子一样跟在挖的进度后面,不会反超。
const PAVE_DIG_RATIO := 3
const IMP_SPEED := 3.0

## 地面状态与色调(土块 → 野地 → 领地板):
##  - WILD_TINT:     挖空后的野地裸土。挖空只是"露出地面",不是"铺好了地";
##                   和领地板拉开色差,一眼分清哪是地、哪是自己铺的领地。
##  - PAVE_HINT_TINT:已下单待铺的提示色。玩家点野地下单后亮起,表示"这格在排队"。
##  - PAVED_TINT:    铺好的领地泥板=DK 式 2×2 泥砖拼板,中央镶红宝石(纯贴图图案)。
const WILD_TINT := Color(0.78, 0.7, 0.55)
const PAVE_HINT_TINT := Color(0.9, 0.82, 0.45)
const PAVED_TINT := Color(1.0, 0.95, 0.85)

## 石质绿光魔法石板:熔岩带架桥专用素材,现在不参与普通铺地。
const BRIDGE_SLAB_TEX := "res://src/assets/textures/floor_paved.png"
const BRIDGE_SLAB_GLOW := "res://src/assets/textures/floor_paved_glow.png"
const BRIDGE_EMISSION := Color(0.2, 0.8, 0.42)
const BRIDGE_EMISSION_MULT := 0.4

## 领地氛围灯:地牢火把般的暖橙光罩住整个已征服地盘,与木地板色调同暖。
const TERRITORY_LIGHT_COLOR := Color(0.9, 0.72, 0.4)
const TERRITORY_LIGHT_ENERGY := 1.0
const TERRITORY_LIGHT_RANGE := 9.0
const TERRITORY_LIGHT_HEIGHT := 4.0

## 临朝砖墙 + 火把间隔:紧贴领地的土块立面变砖墙,但火把不是每块都挂,
## 用坐标哈希按间隔挑一批砖墙块在墙头支火把——DK 的"墙面间隔有照明"。
const TORCH_HASH_A := 31
const TORCH_HASH_B := 57
const TORCH_INTERVAL := 4   # 砖墙哈希对 4 取模 == 0 → 这堵墙挂火把(约每 4 块一火)

const Trace := preload("res://src/scripts/Trace.gd")
const FloorDirtTex := preload("res://src/assets/textures/floor_dirt.png")
const FloorTerritoryTex := preload("res://src/assets/textures/floor_territory.png")
const BlockScene := preload("res://src/scenes/Block.tscn")
const FloorScene := preload("res://src/scenes/Floor.tscn")
const ImpScene := preload("res://src/scenes/Imp.tscn")

## 掉落物(挖空的产出):土块里随机藏着的宝物,挖空那刻翻出来。
## DK 式定案:宝不是"交给挖者",而是落在地上成为世界财产——谁都能看见、不阻碍任何单,
## 等空闲小鬼捡起送回(段②)。它"劳动的结果"也不是"一件活",天然唯一、无需认领闸。
const PICKUP_SIZE := 0.4           # 相比土块 1.0 缩小,一眼认出是"翻出来的一口宝"
const PICKUP_TINT := Color(0.9, 0.72, 0.3)   # DK 金色:宝就该亮眼,和土色分开
const PICKUP_CHANCE := 0.25        # 普通土挖空时翻出宝的概率(宝随机藏在土块中)
const NEST_CENTER := Vector2i(6, 6)  # 巢穴送达点:出生房(4..7)中央格,宝送抵此格即入巢

var _grid := PackedInt32Array()
var _blocks := {}
var _floors := {}
var _dig_orders: Array[Dictionary] = []   # 挖土公告板:每单一张"卡",一卡多栏
var _pave_orders: Array[Dictionary] = []  # 铺地公告板:与挖土同一套认领/三道闸/策略,铺好落地才撤卡
var _imps: Array[Node3D] = []
var _job_strategy: Callable              # 取单策略槽位(可替换),_ready 里默认绑最近优先
var _territory_light: OmniLight3D        # 领地氛围灯,位置/范围在 _process 里随领地漂移

## 领主地板标记层:cell → true。与 _grid 正交——是否可通行看 _grid(EMPTY 即可走),
## 是否归领主所有看 _paved。把两种事实塞进一个枚举会互相污染,分两层各管一事。
var _paved := {}

## 地上的宝:cell → Node3D。宝是"挖空落地"的世界财产,有且只有登录在这本账上,
## 小鬼才知道哪里躺着宝、才能去捡。一粒格至多躺一件(宝在挖空那刻落地),格子天生唯一。
var _pickups := {}

## 宝的认领表:cell → 认领的小鬼。「一件宝一个小鬼」的铁律靠它落地——
## 与挖/铺公告板的 claimed_by 同一思想,只是宝天生唯一,认领上限恒为 1。
var _pickup_claims := {}

## 日志去重:领单配额状态只有变了才打(否则每帧每只空闲鬼各刷一行,淹掉有用信息)
var _last_fetch_sig := ""


func _ready() -> void:
	_job_strategy = _strategy_nearest   # 默认策略:曼哈顿距离最近
	_build_grid()
	_carve_start_room()
	_build_blocks()
	_refresh_wall_blocks()   # 出生房周边土块立刻变身砖墙+挂火把
	_build_territory_light()


## 领地氛围灯:挂在领地中心上方的一盏绿晕 OmniLight。
## DK 式光照分布的核心——全局环境光调暗后,野地/墙面昏沉,
## 已铺的领主地板由这盏随领地漂移的绿光罩着,一眼是"被征服的地盘"。
## 位置每帧按全部领地块的质心慢慢滑动,不手动摆点、不写死坐标。
func _build_territory_light() -> void:
	_territory_light = OmniLight3D.new()
	_territory_light.light_color = TERRITORY_LIGHT_COLOR
	_territory_light.light_energy = TERRITORY_LIGHT_ENERGY
	_territory_light.omni_range = TERRITORY_LIGHT_RANGE
	add_child(_territory_light)


func _process(_delta: float) -> void:
	_auto_pave_scan()          # 空闲鬼自动铺地:紧跟挖空进度涓流下单
	_update_territory_light()  # 领地光随质心漂移,随规模扩大光照范围


func _build_grid() -> void:
	_grid.resize(GRID * GRID)
	_grid.fill(DIRT)


func _carve_start_room() -> void:
	for z in range(4, 8):
		for x in range(4, 8):
			_grid[z * GRID + x] = EMPTY
			_paved[Vector2i(x, z)] = true   # 出生房=领主初始领地,默认已铺


func _build_blocks() -> void:
	for z in GRID:
		for x in GRID:
			var cell := Vector2i(x, z)
			if _grid[z * GRID + x] != DIRT:
				_place_floor(cell)
				continue
			var block := BlockScene.instantiate()
			add_child(block)
			block.position = _cell_to_local(cell)
			_blocks[cell] = block


## 地皮在 cell 上铺一层"土面"薄片。挖空后的土块回归同一片地表,不再露出虚空。
## 地皮是纯视觉层:状态账本仍是 EMPTY(可通行),BFS/出生都不受影响。
## 颜色由 _floor_tint 按状态推导,三档只落在已有单面的材质色上,不叠第二个面——
## 从物理上杜绝 z-fighting。幂等加持:已铺过野地的格子再被铺成领地时,原地改色。
##
## 两张地板共用同一套采样参数:一格顶面 = 一整张纹理铺满(PlaneMesh UV 0..1)。
##   - 野地(floor_dirt):每格铺满同一张泥土地板纹理,无缝平铺成整片;
##   - 领地板(floor_territory):DK 式"一格一块 2×2 泥砖+中央红宝石"的整图,
##     每格独立铺满,一块板一颗红宝石,不再跨格拼图。红宝石只作贴图图案,
##     emission 关闭,不做发光渲染。
func _place_floor(cell: Vector2i) -> void:
	var floor: Node3D
	if _floors.has(cell):
		floor = _floors[cell]
	else:
		floor = FloorScene.instantiate()
		add_child(floor)
		floor.position = _cell_to_local(cell) + Vector3(0, -0.45, 0)
		var mat: BaseMaterial3D = floor.mesh.surface_get_material(0)
		var inst: BaseMaterial3D = mat.duplicate()
		floor.material_override = inst
		_floors[cell] = floor
	var inst_mat := floor.material_override as BaseMaterial3D
	if _paved.has(cell):
		inst_mat.albedo_texture = FloorTerritoryTex
		inst_mat.albedo_color = PAVED_TINT
		inst_mat.uv1_offset = Vector3(0.0, 0.0, 0.0)   # 每格重复整图:一块板一颗红宝石
		inst_mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
		inst_mat.emission_enabled = false              # 红宝石是贴图图案,不发光渲染
	else:
		inst_mat.albedo_texture = FloorDirtTex
		inst_mat.albedo_color = _floor_tint(cell)
		inst_mat.uv1_offset = Vector3(0.0, 0.0, 0.0)   # 每格顶面铺满同一张野地纹理
		inst_mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
		inst_mat.emission_enabled = false


## 状态 → 色调 的推导:归主 = 领主石板,有待铺订单 = 提示色,其余挖空 = 野地。
## 只读三张状态簿,不在此处写任何账——色调永远跟着状态走,不会各说各话。
func _floor_tint(cell: Vector2i) -> Color:
	if _paved.has(cell):
		return PAVED_TINT
	if _get_pave_order(cell) != null:
		return PAVE_HINT_TINT
	return WILD_TINT


func spawn_imp(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	if _grid[cell.y * GRID + cell.x] != EMPTY:
		return false
	var imp := ImpScene.instantiate()
	add_child(imp)
	imp.position = _cell_to_local(cell)
	imp.dungeon = self
	imp.imp_id = _imps.size()   # 日志用编号:0、1、2…谁干的活一眼认人
	imp.set_cell(cell)
	_imps.append(imp)
	Trace.event("IMP", "召唤 小鬼#%d @ %s" % [imp.imp_id, cell])
	return true


# --- 坐标换算 ---

func _cell_to_local(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - (GRID - 1) / 2.0, 0.5, cell.y - (GRID - 1) / 2.0)


func cell_to_local(cell: Vector2i) -> Vector3:
	return _cell_to_local(cell)


func world_to_cell(world_pos: Vector3) -> Vector2i:
	var local := to_local(world_pos)
	return Vector2i(
		floori(local.x + GRID / 2.0),
		floori(local.z + GRID / 2.0)
	)


func is_diggable(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	return _grid[cell.y * GRID + cell.x] == DIRT


func is_clear(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	return _grid[cell.y * GRID + cell.x] == EMPTY


func is_paved(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	return _paved.has(cell)


func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID and cell.y < GRID


# --- 指令层:玩家下订单 ---

func mark_dig(cell: Vector2i) -> bool:
	if not is_diggable(cell):
		return false
	if _get_order(cell) != null:
		return false
	_grid[cell.y * GRID + cell.x] = QUEUED
	_dig_orders.append({
		"cell": cell,
		"work": DIRT_WORK,
		"claimed_by": [],      # 认领名单:谁来干这单,把谁登记进来
	})
	_set_dig_selected(cell, true)
	Trace.event("DIG", "下单 %s (挖土公告板 %d 张)" % [cell, _dig_orders.size()])
	return true


## 框选批量下单:矩形内所有 DIRT 格一次性入队。
## 归一化(min/max)在此处做——从右下往左上拖、反着拖,遍历域都一样。
## 单格护盾 mark_dig 幂等:重复框住的格直接跳过,无需额外去重。
func mark_dig_rect(a: Vector2i, b: Vector2i) -> int:
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	var count := 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if mark_dig(Vector2i(x, y)):
				count += 1
	return count


## 铺领地板(DK 领主模式)下单:领主地板只能从已有领地逐格向外扩张,禁止隔空圈地。
## 三道闸:1. 目标格必须已是空地(没土、没在挖);2. 该格必须尚未铺过领地、也无重复单;
##         3. 四邻里至少有一格已是领地(出生房 4..7 即初始领地,从这里起笔)。
## 通过后就近贴一张铺地订单(提示色),让瞎逛的小鬼按订单去认领、走过去、干完——
## 与挖土共用同一套公告板三道闸 + 认领 + 策略,只差订单种类。真正写 _paved 账
## 发生在小鬼落地干完那一刻(pave_at,见执行层),下单本身绝不改账。
## 只改色、不叠面,与 _place_floor 的零 z-fighting 约定一致。
func pave(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	if _grid[cell.y * GRID + cell.x] != EMPTY:
		return false
	if _paved.has(cell):
		return false
	if _get_pave_order(cell) != null:
		return false
	if not _has_paved_neighbor(cell):
		return false
	_pave_orders.append({
		"cell": cell,
		"work": PAVE_WORK,
		"claimed_by": [],      # 认领名单:一格一鬼,名单防呆
	})
	_place_floor(cell)         # 下单即亮提示色:这格在排队等铺,还不是领地
	Trace.event("PAVE", "下单 %s (铺地公告板 %d 张)" % [cell, _pave_orders.size()])
	return true


func _has_paved_neighbor(cell: Vector2i) -> bool:
	for n in _neighbors(cell):
		if _paved.has(n):
			return true
	return false


## 自动铺地:自由小鬼紧跟挖土进度,自己动手把已挖空且贴着领地的格子铺成领主地板。
## 玩家不做的事,小鬼会做——这正是 DK2 里领主工坊的手感:铲子一旦动起来,
## 挖空的边缘就有人跟进铺地,不用玩家一趟趟手动点。
##
## 纪律一:【铺要在挖的总进度之后】。自动铺地只扫"已挖空(EMPTY)+邻接领地"的格,
##         和手点一样走 pave() 的三道闸——土没挖空绝不上板,绝不会超前抢挖。
## 纪律二:【涓流式】。每帧最多新增 AUTO_PAVE_BUDGET 张订单,任由公布牌就近认领。
##         既保证"有活就有人接",又不挤占手点/框选的挖土节奏。
## 纪律三:【零新增规则】。复用 pave() 的讲解与闸门,"玩家手点铺地"和"小鬼自主铺地"
##         是同一条流水线,只不过后者连点单都省了。
const AUTO_PAVE_BUDGET := 4   # 自动铺地涓流:每帧最多新增几张铺地订单

func _auto_pave_scan() -> void:
	var added := 0
	for z in GRID:
		for x in GRID:
			if added >= AUTO_PAVE_BUDGET:
				return
			var cell := Vector2i(x, z)
			if _grid[z * GRID + x] != EMPTY:
				continue
			if _paved.has(cell):
				continue
			if _get_pave_order(cell) != null:
				continue
			if not _has_paved_neighbor(cell):
				continue
			pave(cell)   # 与手点同一道闸:公开给出的三条纪律都在这里生效
			added += 1


## 领地氛围灯每帧跟随领地漂移:位置平滑滑向全体领地块的质心,
## 光晕范围随领地块数缓慢变宽(设了上限,防全图通亮),但绿光始终罩着已征服的地盘。
## 由 _process 驱动;领地尚未存在时(理论上只有开局一瞬)什么都不做。
func _update_territory_light() -> void:
	if _paved.is_empty():
		return
	var sum := Vector2.ZERO
	for cell in _paved:
		sum += Vector2(cell)
	var centroid := sum / _paved.size()
	var target_pos: Vector3 = _cell_to_local(
		Vector2i(roundi(centroid.x), roundi(centroid.y))
	) + Vector3(0, TERRITORY_LIGHT_HEIGHT, 0)
	_territory_light.global_position = _territory_light.global_position.lerp(target_pos, 0.08)
	_territory_light.omni_range = clampf(
		TERRITORY_LIGHT_RANGE + _paved.size() * 0.12,
		TERRITORY_LIGHT_RANGE,
		TERRITORY_LIGHT_RANGE * 1.6
	)


func fetch_job(from_cell: Vector2i, imp: Node3D) -> Dictionary:
	# ── 世界规则层(固定在 Dungeon,任何策略都躲不掉)────────────────
	# 挖土单: 状态闸(还是 QUEUED?) + 认领闸(人数) + 可达闸(单旁有可站空地)
	# 铺地单: 状态闸(格还空着且未归主) + 认领闸(一单一人) + 可达闸(格本身可站)
	# 两类单共用同一认领表、同一道三道闸,只有订单种类字段不同——
	# 取单按"认领配额"分流,不是二选一:
	#   挖活还在进行时:允许去铺的配额 = 已认领土单的小鬼数 / PAVE_DIG_RATIO。
	#       配额用完了就不再放铺,空闲小鬼一律补挖;配额有富余且铺地有单 → 才分人去铺。
	#   挖活彻底结束(土单全清)时:铺军全上清尾,不再设限。
	# 结果:只要还有土要挖,铺的永远追不上挖的——铺的小鬼像影子一样跟在后面。
	var dig_candidates := _collect_dig_candidates()
	var pave_candidates := _collect_pave_candidates()
	var digging := _claimed_total(_dig_orders)
	var paving := _claimed_total(_pave_orders)
	_log_quota(digging, paving, dig_candidates.size(), pave_candidates.size())
	var digging_busy := digging > 0 or not dig_candidates.is_empty()
	if digging_busy:
		var pave_quota := int(digging / float(PAVE_DIG_RATIO))
		if pave_quota > paving and not pave_candidates.is_empty():
			return _claim_from_candidates(from_cell, imp, pave_candidates)
		if not dig_candidates.is_empty():
			return _claim_from_candidates(from_cell, imp, dig_candidates)
		return {}
	if not pave_candidates.is_empty():
		return _claim_from_candidates(from_cell, imp, pave_candidates)
	return {}


## 配额状态日志:挖/铺认领数、当前铺地配额、两类可领候选数——"为什么没人铺"
## 这道题的三个数都在这一行里(配额=0?没铺单?没挖单?)。状态不变不重复打。
func _log_quota(digging: int, paving: int, dig_cand: int, pave_cand: int) -> void:
	if not Trace.enabled:
		return
	var sig := "dig=%d pave=%d quota=%d digCand=%d paveCand=%d" % [
		digging, paving, int(digging / float(PAVE_DIG_RATIO)), dig_cand, pave_cand
	]
	if sig == _last_fetch_sig:
		return
	_last_fetch_sig = sig
	Trace.event("QUOTA", sig)


## 统计某类订单一共有多少只小鬼认领了(认领即"在册开工")
func _claimed_total(orders: Array) -> int:
	var total := 0
	for order in orders:
		total += (order["claimed_by"] as Array).size()
	return total


## 收集当前可领的挖土单(过了状态闸+认领闸+可达闸)
func _collect_dig_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for order in _dig_orders:
		var cell: Vector2i = order["cell"]
		# 懒查询:这张单的土是否还是"在挖状态"?已被别人挖空就跳过
		if _grid[cell.y * GRID + cell.x] != QUEUED:
			continue
		# 认领闸门:同单认领人数已满 → 这张单不再接客
		var claimed: Array = order["claimed_by"]
		if claimed.size() >= CLAIM_CAP:
			continue
		# 可达性闸:单旁边连一个能站人的空地都没有 → 封闭砖,直接下榜
		var approach := _nearest_walkable_neighbor(cell)
		if approach == Vector2i(-1, -1):
			continue
		candidates.append({
			"cell": cell,
			"kind": "dig",
			"approach": approach,
			"claimed": claimed,
		})
	return candidates


## 收集当前可领的铺地单(过了状态闸+认领闸+可达闸)
func _collect_pave_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for order in _pave_orders:
		var cell: Vector2i = order["cell"]
		# 懒查询:这格是否已被别人铺好或归主?铺好就下榜,不派工人白跑
		if _paved.has(cell):
			continue
		# 认领闸门:一格一鬼,满额不再接客
		var claimed: Array = order["claimed_by"]
		if claimed.size() >= PAVE_CAP:
			continue
		# 可达性闸:格本身已是空地可站,站上去即开工;邻接领地下单时已验过
		if not _is_walkable(cell):
			continue
		candidates.append({
			"cell": cell,
			"kind": "pave",
			"approach": cell,
			"claimed": claimed,
		})
	return candidates


## 从候选池里走"策略挑选 → BFS路径 → 登记认领"公共闭环
func _claim_from_candidates(from_cell: Vector2i, imp: Node3D, candidates: Array[Dictionary]) -> Dictionary:
	if candidates.is_empty():
		return {}
	# ── 策略层(可替换槽位):从合法候选中挑一张 ─────────────────
	var chosen: Dictionary = _job_strategy.call(from_cell, candidates)
	# 策略也可能"全部放弃"(预留:高级策略应在无合适单时主动放行),空手而归
	if chosen.is_empty():
		return {}
	var chosen_cell: Vector2i = chosen["cell"]
	# 对策略挑中的这一张,才做昂贵的 BFS 路径(不为所有候选都算路)
	var chosen_approach: Vector2i = chosen["approach"]
	var path := find_path(from_cell, chosen_approach)
	if path.is_empty():
		return {}
	var chosen_claimed: Array = chosen["claimed"]
	chosen_claimed.append(imp)   # 登记认领:小鬼实例本身进名单,无需额外ID
	Trace.event("CLAIM", "%s %s ← 小鬼#%s (该单认领 %d 只)" % [
		chosen["kind"], chosen_cell, imp.get("imp_id"), chosen_claimed.size()
	])
	return {"order": chosen_cell, "path": path, "kind": chosen["kind"]}


## 默认选单策略:曼哈顿距离最近优先。
## Callable 槽位的用法:策略 = 一个函数引用,签名固定 (from_cell, candidates) → 返回选中的卡。
## 换策略 = 给 _job_strategy 赋一个新 Callable,世界规则(三道闸)一行都不用改。
func _strategy_nearest(from_cell: Vector2i, candidates: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = candidates[0]
	var best_dist := 0x7fffffff
	for card in candidates:
		var cell: Vector2i = card["cell"]
		var dist := absi(cell.x - from_cell.x) + absi(cell.y - from_cell.y)
		if dist < best_dist:
			best_dist = dist
			best = card
	return best


## 公开旋钮:更换取单策略。策略 = 一个 Callable,签名 (from_cell, candidates) → 选中的卡。
## 世界规则(状态/认领/可达三道闸)在 fetch_job 内固定,换策略只影响"挑哪张",这就是"换表不换房"。
func set_job_strategy(strategy: Callable) -> void:
	_job_strategy = strategy


func _get_order(cell: Vector2i) -> Variant:
	for order in _dig_orders:
		if order["cell"] == cell:
			return order
	return null


func _get_pave_order(cell: Vector2i) -> Variant:
	for order in _pave_orders:
		if order["cell"] == cell:
			return order
	return null


# --- 执行层:小鬼挖土 ---

func get_block_at(cell: Vector2i) -> Node3D:
	return _blocks.get(cell)


func dig_at(cell: Vector2i) -> void:
	if not is_in_bounds(cell):
		return
	if _grid[cell.y * GRID + cell.x] != QUEUED:
		return
	_grid[cell.y * GRID + cell.x] = EMPTY
	var block = _blocks.get(cell)
	if block:
		_blocks.erase(cell)
		block.queue_free()
	_place_floor(cell)   # 挖空的土块回归野地色:留一层地皮,不再一眼看到虚空
	_clear_claims(cell)
	Trace.event("DIG", "完成 %s (挖土公告板剩 %d 张)" % [cell, _dig_orders.size()])
	# 挖空那刻掷骰:宝随机藏在土块中,翻中了就把宝落在这格地上。落在地是 DK 式,
	# 世界财产谁都能看见、不阻碍任何单;不是交给挖者(段②才谈谁捡)。
	if randf() < PICKUP_CHANCE:
		_spawn_pickup(cell)


## 宝物生产+落地(DK 式):当场 new 一个 0.4 金块,add_child 到世界、
## 躺在刚挖空的那格地上。宝是"蹲在空地上等手捡"的世界财产,无人携带、
## 不影响 BFS/订单/铺地——谁也看不见它的存在,它也不阻碍任何单。
func _spawn_pickup(cell: Vector2i) -> void:
	var pickup := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * PICKUP_SIZE
	pickup.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PICKUP_TINT
	pickup.material_override = mat
	add_child(pickup)
	pickup.position = _cell_to_local(cell) + Vector3(0, 0.45, 0)  # 地面略高,躺在土皮之上不穿模
	_pickups[cell] = pickup   # 上账:宝登录世界账本,小鬼才查得到、才捡得走
	Trace.event("PICK", "落地 %s (地上待捡 %d 件)" % [cell, _pickups.size()])


## 懒查询(世界回答"离我最近的可捡宝在哪"):扫 _pickups 账本,
## 回最近的 cell+引用;一件都没有(或只剩出生房里的段③仓货)回空字典。
## 出生房(4..7)内的宝不是"活本"——那是已送达、待段③计数的仓货,不再派捡单。
## 【一件宝一个小鬼】已被别的小鬼认领的宝对后来者不可见:看不见就不会扑上去,
## 自然回去领挖/铺单,不需要额外让路逻辑。
func find_nearby_pickup(from_cell: Vector2i) -> Dictionary:
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_dist := 0x7fffffff
	for cell in _pickups:
		if cell.x >= 4 and cell.x <= 7 and cell.y >= 4 and cell.y <= 7:
			continue
		if _pickup_claims.has(cell):
			continue   # 认领闸:已有小鬼在搬这件,别人不许再来
		var dist := absi(cell.x - from_cell.x) + absi(cell.y - from_cell.y)
		if dist < best_dist:
			best_dist = dist
			best_cell = cell
	if best_cell == Vector2i(-1, -1):
		return {}
	return {"cell": best_cell, "pickup": _pickups[best_cell]}


## 认领一件宝(原子闸,与挖/铺的认领名单同一思想):登记成功才出发去搬。
## 一件宝一个小鬼——已被别人认领就回 false,让这只鬼去领挖/铺单。
func claim_pickup(cell: Vector2i, imp: Node3D) -> bool:
	if not _pickups.has(cell) or _pickup_claims.has(cell):
		return false
	_pickup_claims[cell] = imp
	Trace.event("PICK", "认领 %s ← 小鬼#%s" % [cell, imp.get("imp_id")])
	return true


## 释放认领:宝离开这件活(被捡起 / 送出 / 掉落)时必须调用,
## 否则认领名额被永久占着,这件宝再也没人看得见。
func release_pickup_claim(cell: Vector2i) -> void:
	_pickup_claims.erase(cell)


## 捡走 = 真实接单(原子动作):从世界账本上取走并交出那件宝。
## 「发现宝」和「拿到宝」是两件事:多个鬼可以同时看见同一件宝、都朝它走,
## 但只有从账本上取到的那一只才算接单成功——取不到(已被别人先取走)回 null,
## 后到者拿 null 撕单。世界账本才是凭据,不是手里的节点引用(节点 reparent 后仍有效)。
func take_pickup(cell: Vector2i) -> Node3D:
	var pickup: Node3D = _pickups.get(cell)
	if pickup == null:
		return null
	_pickups.erase(cell)
	release_pickup_claim(cell)   # 已到手:认领闸交还,这件宝不再是"待捡活"
	Trace.event("PICK", "出账 %s (地上待捡剩 %d 件)" % [cell, _pickups.size()])
	return pickup


## 送达(权威动作,与 dig_at/pave_at 同族):宝入巢——钉回巢穴中央地上,
## 不住 _pickups 账(已送达=不再是"待捡活"),位置由世界写死,幂等。
## 段③在此时才计数+堆叠;本段只做"归位",不记账累计。由小鬼走到巢穴格调用。
## 注意:宝此刻的爹不一定是 Dungeon(小鬼背着时已被 reparent 到小鬼身上),
## 所以先无脑解绑再挂回世界树——不假设爹是谁,摘下来按回去,爹错了就换对的。
func deliver_at(pickup: Node3D) -> void:
	if not is_instance_valid(pickup):
		return
	if pickup.get_parent() != null:
		pickup.get_parent().remove_child(pickup)
	add_child(pickup)
	pickup.position = _cell_to_local(NEST_CENTER) + Vector3(0, 0.45, 0)  # 卧在巢穴中央地面上
	Trace.event("PICK", "送达巢穴 %s" % NEST_CENTER)


## 掉落(权威动作,与 deliver_at 同族):宝从背上放回世界地上。兜底用——理论上
## 只有"捡起后发现回巢无路"才会走这里:宝滚回原样,重进 _pickups 待捡账等别人。
## 世界账只由世界写,小鬼调用它,绝不伸手进 _pickups 内部。
func drop_pickup(pickup: Node3D, cell: Vector2i) -> void:
	if not is_instance_valid(pickup):
		return
	if pickup.get_parent() != null:
		pickup.get_parent().remove_child(pickup)
	add_child(pickup)
	pickup.position = _cell_to_local(cell) + Vector3(0, 0.45, 0)
	_pickups[cell] = pickup      # 重新上帐:它又是一件待捡的世界财产
	release_pickup_claim(cell)   # 掉落回世界地上的宝=无人认领,重新对所有人可见
	Trace.event("PICK", "掉落回 %s" % cell)


# 订单真正干完(土挖空)那一刻,才把这张卡从公告板撤下,认领名单作废
func _clear_claims(cell: Vector2i) -> void:
	for i in _dig_orders.size():
		if _dig_orders[i]["cell"] == cell:
			_dig_orders.remove_at(i)
			return


# 铺地订单干完(格子落地)那一刻撤卡:只撤自己这一类的卡,不碰挖土单
func _clear_pave_claims(cell: Vector2i) -> void:
	for i in _pave_orders.size():
		if _pave_orders[i]["cell"] == cell:
			_pave_orders.remove_at(i)
			return


# 小鬼把工作做完,领地才正式落地:写领地归属账 + 覆写就地地毯为石板色 + 撤单。
# 懒查询的最后一站——即使没人下单,领主直接宣示主权也走这里,不另开门路。
func pave_at(cell: Vector2i) -> void:
	if not is_in_bounds(cell):
		return
	if _grid[cell.y * GRID + cell.x] != EMPTY:
		return
	if _paved.has(cell):
		_clear_pave_claims(cell)   # 已归主就不用再铺,顺手清掉残留订单
		return
	_paved[cell] = true
	_place_floor(cell)             # 原地改色为石板,由 _floor_tint 推导
	_refresh_wall_blocks()         # 领地扩张 → 邻接土块可能升级为临朝砖墙
	_clear_pave_claims(cell)
	Trace.event("PAVE", "完成 %s (已铺 %d 格)" % [cell, _paved.size()])


# 铺地工作进度条:小鬼施工期间把提示色逐步推移向石板色,干完即定格。
# 只改材质色,不叠面(零 z-fighting);进度归零由小鬼自己调 pave_at 收尾。
func set_pave_progress(cell: Vector2i, ratio: float) -> void:
	if not _floors.has(cell):
		return
	var inst_mat: BaseMaterial3D = _floors[cell].material_override as BaseMaterial3D
	inst_mat.albedo_color = PAVE_HINT_TINT.lerp(PAVED_TINT, ratio)


# --- 寻路(BFS) ---

func find_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not is_in_bounds(from_cell) or not is_in_bounds(to_cell):
		return path
	if not _is_walkable(to_cell):
		return path
	if from_cell == to_cell:
		path.append(to_cell)
		return path

	var visited := {from_cell: true}
	var prev := {}
	var frontier: Array[Vector2i] = [from_cell]

	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		for n in _neighbors(cur):
			var key := Vector2i(n.x, n.y)
			if not _is_walkable(key) or visited.has(key):
				continue
			visited[key] = true
			prev[key] = cur
			if key == to_cell:
				frontier.clear()
				break
			frontier.append(key)

	if not visited.has(to_cell):
		return path

	var cursor: Vector2i = to_cell
	path.append(cursor)
	while cursor != from_cell:
		cursor = prev.get(cursor, from_cell)
		path.append(cursor)
	path.reverse()
	return path


func _neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.append(Vector2i(cell.x + 1, cell.y))
	result.append(Vector2i(cell.x - 1, cell.y))
	result.append(Vector2i(cell.x, cell.y + 1))
	result.append(Vector2i(cell.x, cell.y - 1))
	return result


func _nearest_walkable_neighbor(cell: Vector2i) -> Vector2i:
	for n in _neighbors(cell):
		if _is_walkable(n):
			return n
	return Vector2i(-1, -1)


func _is_walkable(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	return _grid[cell.y * GRID + cell.x] == EMPTY


# --- 视觉状态:选中黄光直接打进土块自身渲染 ---

## 下单点亮、挖空熄灭。不再挂独立黄罩盒:选中态只是土块材质的一个
## uniform,渲染脚本里就地混黄光。土块就一组面,无第二张共面可打。
func _set_dig_selected(cell: Vector2i, selected: bool) -> void:
	var block: Node3D = _blocks.get(cell)
	if block != null:
		block.call("set_dig_selected", selected)


# --- DK 临朝砖墙:领地周边的土块立面变砖墙,间隔墙头挂火把 ---

## 全量刷新所有土块的临朝状态:砖墙 + 火把统一在这里算。
## 出生房落成、每块新领地落地时都会调一次;遍历 20×20 全图,
## 事件驱动(非每帧),400 格的 O(n) 开销可以忽略。
## 顶面宝石纹的判定是"传染式"的——
## 第一层:直接四邻着领地的土块是临朝砖墙(顶面宝石纹);
## 第二层:自己没贴领地、但四邻里夹着 ≥2 块宝石顶(领地板或临朝土块)的
##         土块是"拐角",顶面也该补上宝石纹。逐轮迭代到稳定,角块才不漏。
func _refresh_wall_blocks() -> void:
	var changed := true
	while changed:
		changed = false
		for cell in _blocks:
			var block: Node3D = _blocks[cell]
			if block == null:
				continue
			var wall := _is_territory_front(cell)
			var torch := wall and _wants_torch(cell)
			if block.get("_wall") != wall or block.get("_torch") != torch:
				block.call("set_wall_mode", wall, torch)
				changed = true


## 临朝判定:直接邻接领地,或夹在两块宝石顶之间形成拐角。
## 宝石顶来源统一算"领地 + 已临朝土块",两者一起数——
## 拐角土块自己没贴领地,但视觉上夹在两块宝石顶中间,顶面也应该连贯。
const CORNER_GEM_MIN := 2  # 四邻中至少几块宝石顶,才够得上"拐角"

func _is_territory_front(cell: Vector2i) -> bool:
	if _has_paved_neighbor(cell):
		return true
	var gems := 0
	for n in _neighbors(cell):
		if _paved.has(n):
			gems += 1
			continue
		var nb: Node3D = _blocks.get(n)
		if nb != null and nb.get("_wall"):
			gems += 1
	return gems >= CORNER_GEM_MIN


## 火把间隔:砖墙块用坐标做线性哈希,对 TORCH_INTERVAL 取模归零的挂火把。
## 哈希(A*x + B*y)让同一排砖墙不会整排全亮,而是错落分布,像 DK 插在墙上的火。
func _wants_torch(cell: Vector2i) -> bool:
	return (cell.x * TORCH_HASH_A + cell.y * TORCH_HASH_B) % TORCH_INTERVAL == 0