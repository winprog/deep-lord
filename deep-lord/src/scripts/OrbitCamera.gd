extends Camera3D

@export var target: Node3D

var distance := 8.0
var yaw := 0.0

const MIN_DIST := 4.0
const MAX_DIST := 22.0
## 段①回访(Q8 学生终审):pitch 焊死,不再可调——DK 的机位固定,右键只转 yaw。
## 55°=重俯瞰(全盘布局)但留斜角(墙面/地形立体感),即 DK 经典位。
## 玩家手上只剩一根方向旋钮(yaw),俯仰旋钮从"可调"降级为"常量"
const PITCH := 55.0

## 段②:镜头焦点(Dungeon 不动,滚动只推这根钉)
## 焦点与 Dungeon 解耦:相机绕焦点转,平移只改焦点,世界纹丝不动(world_to_cell 语义才稳)
var orbit_center := Vector3.ZERO
const EDGE_MARGIN := 24.0   # 贴边判定带(像素,定案:输入用输入标准)
var pan_speed := 14.0       # 滚动平移速度(格/秒)

## 段②第三段:焦点平移边界(乙方案:留缓冲)。
## 值是"推"出来的:格子中心 ∈ [-9.5, 9.5],实体边 = ±10(格本身占 1 格);
## 乙=再放开 1.5 格缓冲 → 平移锁定在 ±11.5("地图有界,镜头可探一眼界外"的产品手感)
const PAN_LIMIT := 11.5

func _ready() -> void:
	if target == null:
		target = get_node_or_null("../Dungeon")
	_update_orbit()

## 段②第二段:边缘滚动。滚动是"持续状态"不是"事件"——鼠标停在边角不动也得每帧查,所以放 _process,不放 _unhandled_input
func _process(delta: float) -> void:
	if target == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var vp_size := get_viewport().get_visible_rect().size
	## 方向翻译:屏幕方向穿"相机的鞋"走进世界
	## 屏幕右 = 相机 right 轴(basis.x);屏幕上 = 相机 forward(-basis.z)的水平投影
	var right := global_transform.basis.x
	var forward := -global_transform.basis.z
	## 只留水平分量:焦点只能在地上走,绝不升空/钻地(先砍 y 再归一化)
	right = Vector3(right.x, 0.0, right.z).normalized()
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var move := Vector3.ZERO
	if mouse.x < EDGE_MARGIN:
		move -= right
	elif mouse.x > vp_size.x - EDGE_MARGIN:
		move += right
	if mouse.y < EDGE_MARGIN:
		move += forward
	elif mouse.y > vp_size.y - EDGE_MARGIN:
		move -= forward
	if move != Vector3.ZERO:
		orbit_center += move.normalized() * pan_speed * delta
		_clamp_center()
		_update_orbit()

## 平移界的上锁(唯一副本):终点 clamp 在平移方块的每条边,地图滚不出主窗口。
## 边缘滚动与点击跳转共用这一把锁——任何改写 orbit_center 的入口都要从这里过
func _clamp_center() -> void:
	orbit_center.x = clampf(orbit_center.x, -PAN_LIMIT, PAN_LIMIT)
	orbit_center.z = clampf(orbit_center.z, -PAN_LIMIT, PAN_LIMIT)

## 段③第三段后半:点小地图跳转 = 命令落点统一在这里。拔钉换位 → 上同一把平移锁 → 相机自动跟位
func jump_to(world_pos: Vector3) -> void:
	orbit_center = world_pos
	_clamp_center()
	_update_orbit()

func _unhandled_input(event: InputEvent) -> void:
	var right_down := event is InputEventMouseMotion and bool(event.button_mask & MOUSE_BUTTON_MASK_RIGHT)
	if event is InputEventMouseMotion and right_down:
		yaw -= event.relative.x * 0.3
		## pitch 不在此处——它是常量 PITCH=55,右键只转向、不改俯仰(DK 机位固定)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clamp(distance - 1.0, MIN_DIST, MAX_DIST)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clamp(distance + 1.0, MIN_DIST, MAX_DIST)
	else:
		return
	_update_orbit()

func _update_orbit() -> void:
	if target == null:
		return
	# 首帧:焦点锚定在 Dungeon 出生点,之后平移只改焦点、不改 Dungeon
	if orbit_center == Vector3.ZERO:
		orbit_center = target.global_position
	var pitch_rad := deg_to_rad(PITCH)
	var yaw_rad := deg_to_rad(yaw)
	var horizontal := distance * cos(pitch_rad)
	var offset := Vector3(
		horizontal * sin(yaw_rad),
		distance * sin(pitch_rad),
		horizontal * cos(yaw_rad)
	)
	global_position = orbit_center + offset
	look_at(orbit_center, Vector3.UP)