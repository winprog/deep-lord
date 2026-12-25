extends Node3D

const GRID := 12
const DIRT := 1
const EMPTY := 0
const BlockScene := preload("res://Block.tscn")

var _grid := PackedInt32Array()
var _blocks := {}


func _ready() -> void:
	_build_grid()
	_build_blocks()


func _build_grid() -> void:
	_grid.resize(GRID * GRID)
	_grid.fill(DIRT)


func _build_blocks() -> void:
	for z in GRID:
		for x in GRID:
			var block := BlockScene.instantiate()
			add_child(block)
			block.position = _cell_to_local(Vector2i(x, z))
			_blocks[Vector2i(x, z)] = block


func _cell_to_local(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - (GRID - 1) / 2.0, 0.5, cell.y - (GRID - 1) / 2.0)


func world_to_cell(world_pos: Vector3) -> Vector2i:
	var local := to_local(world_pos)
	return Vector2i(
		floori(local.x + GRID / 2.0),
		floori(local.z + GRID / 2.0)
	)


func is_diggable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= GRID or cell.y >= GRID:
		return false
	return _grid[cell.y * GRID + cell.x] == DIRT


func dig_at(cell: Vector2i) -> void:
	if not is_diggable(cell):
		return
	_grid[cell.y * GRID + cell.x] = EMPTY
	var block = _blocks.get(cell)
	if block:
		_blocks.erase(cell)
		block.queue_free()