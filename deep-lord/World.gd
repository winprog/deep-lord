extends Node3D

const DIG_PLANE_Y := 0.5
const MAX_DRAG_DIST := 5.0

@onready var dungeon = $Dungeon

var _press_pos := Vector2.ZERO
var _pressed := false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = true
			_press_pos = event.position
		elif _pressed:
			_pressed = false
			if _press_pos.distance_to(event.position) < MAX_DRAG_DIST:
				_try_dig(event.position)


func _try_dig(screen_pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if dir.y >= -0.0001:
		return
	var t := (DIG_PLANE_Y - origin.y) / dir.y
	if t < 0.0:
		return
	var hit := origin + dir * t
	var cell: Vector2i = dungeon.world_to_cell(hit)
	dungeon.mark_dig(cell)