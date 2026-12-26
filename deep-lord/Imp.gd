extends Node3D

const SPEED := 3.0

var dungeon
var _current_cell := Vector2i(-1, -1)
var _path: Array[Vector2i] = []
var _step := 0
var _order_cell := Vector2i(-1, -1)
var _busy := false


func _ready() -> void:
	# @export 兜底:即使场景没连 dungeon,也能从父节点推出来
	if dungeon == null:
		dungeon = get_parent()


func set_cell(cell: Vector2i) -> void:
	_current_cell = cell


func _process(delta: float) -> void:
	if not _busy:
		_try_take_job()
		return
	_move_along_path(delta)


func _try_take_job() -> void:
	var job: Dictionary = dungeon.fetch_job(_current_cell)
	if job.is_empty():
		return
	_order_cell = job["order"]
	_path = job["path"]
	_step = 0
	_busy = true


func _move_along_path(delta: float) -> void:
	if _step >= _path.size():
		_finish_job()
		return
	var target: Vector3 = dungeon.cell_to_local(_path[_step])
	position = position.move_toward(target, SPEED * delta)
	if position.distance_to(target) < 0.05:
		_step += 1


func _finish_job() -> void:
	dungeon.dig_at(_order_cell)
	_current_cell = _order_cell
	_busy = false