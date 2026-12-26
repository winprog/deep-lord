extends Node3D

const GRID := 12
const DIRT := 1
const QUEUED := 2
const EMPTY := 0

const DIRT_WORK := 1.0   # 一块土的总工作量(土的量,与小鬼能力无关)
const CLAIM_CAP := 2     # 同一块土最多被几只小鬼认领(公告板"认领闸门",同单认领总量上限)
const IMP_SPEED := 3.0

const BlockScene := preload("res://Block.tscn")
const DigMarkerScene := preload("res://DigMarker.tscn")
const ImpScene := preload("res://Imp.tscn")

var _grid := PackedInt32Array()
var _blocks := {}
var _markers := {}
var _dig_orders: Array[Dictionary] = []   # 公告板:每单一张"卡",一卡多栏
var _imps: Array[Node3D] = []


func _ready() -> void:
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
				continue
			var block := BlockScene.instantiate()
			add_child(block)
			block.position = _cell_to_local(cell)
			_blocks[cell] = block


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


func fetch_job(from_cell: Vector2i, imp: Node3D) -> Dictionary:
	for order in _dig_orders:
		var cell: Vector2i = order["cell"]
		# 懒查询:这张单的土是否还是"在挖状态"?已被别人挖空就跳过
		if _grid[cell.y * GRID + cell.x] != QUEUED:
			continue
		# 认领闸门:同单认领人数已满 → 这张单不再接客
		var claimed: Array = order["claimed_by"]
		if claimed.size() >= CLAIM_CAP:
			continue
		var approach := _nearest_walkable_neighbor(cell)
		if approach == Vector2i(-1, -1):
			continue
		var path := find_path(from_cell, approach)
		if path.is_empty():
			continue
		claimed.append(imp)   # 登记认领:小鬼实例本身进名单,无需额外ID
		return {"order": cell, "path": path}
	return {}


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