extends Node3D

const GRID := 12
const DIRT := 1
const QUEUED := 2
const EMPTY := 0

const DIRT_WORK := 1.0   # 一块土的总工作量(土的量,与小鬼能力无关)
const CLAIM_CAP := 2     # 同一块土最多被几只小鬼认领(公告板"认领闸门",同单认领总量上限)
const IMP_SPEED := 3.0

const BlockScene := preload("res://src/scenes/Block.tscn")
const FloorScene := preload("res://src/scenes/Floor.tscn")
const DigMarkerScene := preload("res://src/scenes/DigMarker.tscn")
const ImpScene := preload("res://src/scenes/Imp.tscn")

var _grid := PackedInt32Array()
var _blocks := {}
var _floors := {}
var _markers := {}
var _dig_orders: Array[Dictionary] = []   # 公告板:每单一张"卡",一卡多栏
var _imps: Array[Node3D] = []
var _job_strategy: Callable              # 取单策略槽位(可替换),_ready 里默认绑最近优先


func _ready() -> void:
	_job_strategy = _strategy_nearest   # 默认策略:曼哈顿距离最近
	_build_grid()
	_carve_start_room()
	_build_blocks()


func _build_grid() -> void:
	_grid.resize(GRID * GRID)
	_grid.fill(DIRT)


func _carve_start_room() -> void:
	for z in range(4, 8):
		for x in range(4, 8):
			_grid[z * GRID + x] = EMPTY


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
## 每格按网格坐标错开纹理采样(uv1_offset),让整片地面成为一张连续大纹理,
## 修"格子交界割裂感":相邻格各显同一张图的相邻切片,接缝纹理连贯。
func _place_floor(cell: Vector2i) -> void:
	if _floors.has(cell):
		return
	var floor := FloorScene.instantiate()
	add_child(floor)
	floor.position = _cell_to_local(cell) + Vector3(0, -0.45, 0)
	var mat: BaseMaterial3D = floor.mesh.surface_get_material(0)
	var inst: BaseMaterial3D = mat.duplicate()
	inst.uv1_offset = Vector3(cell.x as float, 0.0, cell.y as float)
	floor.material_override = inst
	_floors[cell] = floor


func spawn_imp(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	if _grid[cell.y * GRID + cell.x] != EMPTY:
		return false
	var imp := ImpScene.instantiate()
	add_child(imp)
	imp.position = _cell_to_local(cell)
	imp.dungeon = self
	imp.set_cell(cell)
	_imps.append(imp)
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
	_show_marker(cell)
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


func fetch_job(from_cell: Vector2i, imp: Node3D) -> Dictionary:
	# ── 世界规则层(固定在 Dungeon,任何策略都躲不掉)────────────────
	# 1.状态闸:还在挖状态?
	# 2.认领闸:同单认领人数未满?
	# 3.可达闸:单旁存在可站的空地邻居?(封闭砖直接剔,没有小鬼对着它徘徊)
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
			"claimed": claimed,
		})
	if candidates.is_empty():
		return {}
	# ── 策略层(可替换槽位):从合法候选中挑一张 ─────────────────
	var chosen: Dictionary = _job_strategy.call(from_cell, candidates)
	# 策略也可能"全部放弃"(预留:高级策略应在无合适单时主动放行),空手而归
	if chosen.is_empty():
		return {}
	var chosen_cell: Vector2i = chosen["cell"]
	# 对策略挑中的这一张,才做昂贵的 BFS 路径(不为所有候选都算路)
	var chosen_approach := _nearest_walkable_neighbor(chosen_cell)
	var path := find_path(from_cell, chosen_approach)
	if path.is_empty():
		return {}
	var chosen_claimed: Array = chosen["claimed"]
	chosen_claimed.append(imp)   # 登记认领:小鬼实例本身进名单,无需额外ID
	return {"order": chosen_cell, "path": path}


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
	_place_floor(cell)   # 挖空的土块回归地面:留一层地皮,不再一眼看到虚空
	_hide_marker(cell)
	_clear_claims(cell)


# 订单真正干完(土挖空)那一刻,才把这张卡从公告板撤下,认领名单作废
func _clear_claims(cell: Vector2i) -> void:
	for i in _dig_orders.size():
		if _dig_orders[i]["cell"] == cell:
			_dig_orders.remove_at(i)
			return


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


# --- 视觉辅助:待挖黄罩子 ---

func _show_marker(cell: Vector2i) -> void:
	if _markers.has(cell):
		return
	var marker := DigMarkerScene.instantiate()
	add_child(marker)
	marker.position = _cell_to_local(cell)
	_markers[cell] = marker


func _hide_marker(cell: Vector2i) -> void:
	var marker = _markers.get(cell)
	if marker:
		_markers.erase(cell)
		marker.queue_free()