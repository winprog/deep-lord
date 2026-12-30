extends Node3D

const DIG_PLANE_Y := 0.5
const MAX_DRAG_DIST := 5.0

@onready var dungeon = $Dungeon
@onready var tool_panel = $ToolPanel

var _press_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _pressed := false
var _stroking := false
var _active_tool := ""


func _ready() -> void:
	tool_panel.tool_selected.connect(_on_tool_selected)


func _on_tool_selected(tool_id: String) -> void:
	_active_tool = tool_id


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		get_tree().quit()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = true
			_stroking = false
			_press_pos = event.position
			_last_pos = event.position
		elif _pressed:
			_pressed = false
			if _stroking:
				_apply_stroke(_last_pos, event.position)
				_stroking = false
			elif _press_pos.distance_to(event.position) < MAX_DRAG_DIST:
				_handle_click(event.position)
	elif event is InputEventMouseMotion and _pressed \
			and bool(event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if not _stroking and _press_pos.distance_to(event.position) >= MAX_DRAG_DIST:
			_stroking = true
		if _stroking:
			_apply_stroke(_last_pos, event.position)
		if _stroking:
			_last_pos = event.position


func _stroke_line(from_screen: Vector2, to_screen: Vector2) -> void:
	var dist := from_screen.distance_to(to_screen)
	var steps := maxi(1, int(ceil(dist / 4.0)))
	for i in steps + 1:
		var p := from_screen.lerp(to_screen, float(i) / steps)
		var cell := _screen_to_cell(p)
		if cell == Vector2i(-1, -1):
			continue
		if dungeon.is_diggable(cell):
			dungeon.mark_dig(cell)


func _apply_stroke(from_screen: Vector2, to_screen: Vector2) -> void:
	# 同一根"按住拖动"管道,按当前工具分派落子方式:
	# 划线工具 → 沿路径一格格划;框选工具 → 拉一个矩形整片下单
	if _active_tool == "box":
		_box_select(from_screen, to_screen)
	else:
		_stroke_line(from_screen, to_screen)


func _box_select(from_screen: Vector2, to_screen: Vector2) -> void:
	# 框选:两个屏幕点各自转成格坐标,然后全部交给地牢的批量下单。
	# 归一化在指令层(Dungeon)做,这里是输入层只负责"意图→格坐标"。
	var a := _screen_to_cell(from_screen)
	var b := _screen_to_cell(to_screen)
	if a == Vector2i(-1, -1) or b == Vector2i(-1, -1):
		return
	dungeon.mark_dig_rect(a, b)


func _handle_click(screen_pos: Vector2) -> void:
	var cell := _screen_to_cell(screen_pos)
	if cell == Vector2i(-1, -1):
		return
	# 土块:地牢的通用底层动作,永远能下单挖土,不被工具选择挤掉
	if dungeon.is_diggable(cell):
		dungeon.mark_dig(cell)
		return
	# 空地:才轮到顶层工具接管(当前:召唤小鬼/铺领地板)
	match _active_tool:
		"imp":
			dungeon.spawn_imp(cell)
		"pave":
			dungeon.pave(cell)
		_:
			pass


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