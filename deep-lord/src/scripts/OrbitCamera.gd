extends Camera3D

@export var target: Node3D

var distance := 8.0
var pitch := 30.0
var yaw := 0.0

const MIN_PITCH := 5.0
const MAX_PITCH := 89.0

func _ready() -> void:
	if target == null:
		target = get_node_or_null("../Dungeon")
	_update_orbit()

func _unhandled_input(event: InputEvent) -> void:
	var right_down := event is InputEventMouseMotion and bool(event.button_mask & MOUSE_BUTTON_MASK_RIGHT)
	if event is InputEventMouseMotion and right_down:
		yaw -= event.relative.x * 0.3
		pitch = clamp(pitch - event.relative.y * 0.3, MIN_PITCH, MAX_PITCH)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = max(2.0, distance - 1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance += 1.0
	else:
		return
	_update_orbit()

func _update_orbit() -> void:
	if target == null:
		return
	var pitch_rad := deg_to_rad(pitch)
	var yaw_rad := deg_to_rad(yaw)
	var horizontal := distance * cos(pitch_rad)
	var offset := Vector3(
		horizontal * sin(yaw_rad),
		distance * sin(pitch_rad),
		horizontal * cos(yaw_rad)
	)
	global_position = target.global_position + offset
	look_at(target.global_position, Vector3.UP)