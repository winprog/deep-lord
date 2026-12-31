extends Camera3D

@export var target: Node3D

## 2026-12-30 相机改正交(真 DK 斜轴测):透视有近大远小,正交无——方块远近同大,板正的斜棋盘。
## distance 从此只是"相机站位高度"(固定),不影响画面大小;缩放改由 ortho_size 决定。
var distance := 8.0
## 2026-12-30 学生订正(此45非彼45):DK 招牌的"斜45°"(2.5D)不是俯仰角,是绕竖轴的方向角。
## 出生视线从正北(0°)改斜 45° 起步——世界斜着对我们,方块"顶+左+右"三面露出立体感。
## 定制不焊死:yaw 仍是玩家右手的旋钮,这里只是"出生脸朝哪",右键照转。
var yaw := 45.0

## 第7课回访(2026-12-31):近平面截面真根治——相机沿视线后撤。
## 正交下沿视线平移不改画面(无近大远小),只改裁剪;把相机从站位往后推 CAMERA_BACK,
## 近平面这堵墙就落到整张地图后面:size 拉多远、焦点平移到哪,都切不到土块。
## 值是推出来的:最坏情况(焦点平移到角落 (-11.5,-11.5))最近土块在相机近平面后 16.15 格
## → 后撤须 >16.2,取 20 留余量。第7课"抬高落点"只是把墙往下推 0.55 格(治标):
## 墙落在 v=-5.99,默认 size=10 的底边是 -5 刚好藏住,size>12 底边越过它截面就回来。
const CAMERA_BACK := 20.0

## 正交视野垂直尺寸(size,世界单位)——这是正交相机唯一的缩放旋钮。
## 值来自账本:16:9 下垂直:水平≈1:1.78;要第一眼看清 ~18×10 格的舞台,故出生 size=10;
## 下界 4=局部特写,上界 16=近全图(接近但不越界,黑空压边角)。"值谁推的":老师推的,判据你带走了
const MIN_SIZE := 4.0
const MAX_SIZE := 16.0
var ortho_size := 10.0
## 段①回访(Q8 学生终审):pitch 焊死,不再可调——DK 的机位固定,右键只转 yaw。
## PITCH(俯仰角)留 45°=甲档(学生 2026-12-30 定案):比 DK(约30°斜视)稍高,全局看得更全;
## 2.5D 立体感另有一个"彼45"——方位角 yaw 起步 45°,见上方 yaw 注释,与 PITCH 无关。
## 玩家手上只剩一根方向旋钮(yaw),俯仰旋钮从"可调"降级为"常量"
const PITCH := 45.0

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
	## 正交投影 = 斜轴测(2.5D)的投影方式:无近大远小,方块远近同大。
	## 由脚本统一声明,场景里不另设 projection——单事实源在这里,别去 .tscn 分账
	projection = Camera3D.PROJECTION_ORTHOGONAL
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
		## pitch 不在此处——它是常量 PITCH=45,右键只转向、不改俯仰(DK 机位固定)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			ortho_size = clamp(ortho_size - 1.0, MIN_SIZE, MAX_SIZE)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			ortho_size = clamp(ortho_size + 1.0, MIN_SIZE, MAX_SIZE)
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
	## 视线落点 = 焦点正上方 1 格(土块顶面),不瞄地面 y=0:定的是"屏幕中心落在哪",
	## 让焦点钉在土块顶面这一层(画面构图),与近平面无关——近平面由下面的后撤治
	look_at(orbit_center + Vector3(0, 1.0, 0), Vector3.UP)
	## 第7课回访:沿相机自身 +Z(视线反方向)后撤。正交下画面逐像素不变,只把近平面墙推出场景
	global_position += global_transform.basis.z * CAMERA_BACK
	## 正交投影下 size=视野垂直高度(世界单位)才是缩放旋钮;
	## 必须每次跟位同拍写入,否则滚轮改了 ortho_size、相机没有 sync → 画面纹丝不动(易漏!)
	size = ortho_size