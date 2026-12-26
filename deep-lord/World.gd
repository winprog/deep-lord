extends Node3D

const DIG_PLANE_Y := 0.5
const MAX_DRAG_DIST := 5.0

@onready var dungeon = $Dungeon
@onready var tool_panel = $ToolPanel

var _press_pos := Vector2.ZERO
var _pressed := false
var _active_tool := ""


func _ready() -> void:
	tool_panel.tool_selected.connect(_on_tool_selected)


func _on_tool_selected(tool_id: String) -> void:
	_active_tool = tool_id


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = true
			_press_pos = event.position
		elif _pressed:
			_pressed = false
			if _press_pos.distance_to(event.position) < MAX_DRAG_DIST:
				_handle_click(event.position)


func _handle_click(screen_pos: Vector2) -> void:
	var cell := _screen_to_cell(screen_pos)
	if cell == Vector2i(-1, -1):
		return
	match _active_tool:
		"imp":
			dungeon.spawn_imp(cell)
		_:
			dungeon.mark_dig(cell)


func _screen_to_cell(screen_pos: Vector2) -> Vector2i:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2i(-1, -1)
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if dir.y >= -0.0001:
		return Vector2i(-1, -1)
	var t := (DIG_PLANE_Y - origin.y) / dir.y
	if t < 0.0:
		return Vector2i(-1, -1)
	var hit := origin + dir * t
	return dungeon.world_to_cell(hit)