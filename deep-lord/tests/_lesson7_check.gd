extends SceneTree
## 第7课验收:世界视图控制(退出码断言)
## 核实点:
##   P1 映射往返一致性——多个世界点经 官方 unproject_position(正推) 得像素,
##       再经 MinimapPanel._pixel_to_world(手写反推) 回到世界,误差必须在容差内。
##       官方管线 vs 手写公式 相互对照,撞得上才算公式可信。
##   P2 jump_to 命令生效——orbit_center 被拔到目标世界位置。
##   P3 平移边界兜底——跳向地图外(±20)会被 PAN_LIMIT(±11.5) 夹回。
##   P4 回归——PITCH 焊死 45、distance clamp [4,16]。
## 退出码:全绿 0;任一 FAIL 非 0。

var world: Node3D
var orbit_cam: Node3D
var panel: SubViewportContainer
var minimap_cam: Camera3D
var _frame := 0
var _state := "p1"


func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	orbit_cam = world.get_node("MainCamera")
	panel = world.get_node("MinimapLayer/MinimapContainer")
	minimap_cam = world.get_node("MinimapLayer/MinimapContainer/MinimapViewport/MinimapCamera")


func _process(delta: float) -> bool:
	_frame += 1
	match _state:
		"p1":
			_state = _roundtrip_check()
			return false
		"p2":
			_state = _jump_to_check()
			return false
		"p3":
			_state = _clamp_check()
			return false
		"p4":
			_state = _regression_check()
			return false
		_:
			print("第7课验收全绿(EXIT=0):映射往返/jump_to/平移兜底/回归")
			quit(0)
			return true


## P1 往返:世界 → unproject(官方正推) → _pixel_to_world(手写反推) → 世界
func _roundtrip_check() -> String:
	# 相机 _ready 里执行完 look_at 才有正确 basis,给两帧余量后测
	if _frame < 3:
		return "p1"
	var samples := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(10.0, 0.0, 10.0),
		Vector3(-10.0, 0.0, -10.0),
		Vector3(6.5, 0.0, -4.0),
		Vector3(-8.0, 0.0, 3.5),
	]
	const EPS := 0.6  # 正交相机俯视下 unproject 的像素→世界误差余量
	for i in samples.size():
		var px: Vector2 = minimap_cam.unproject_position(samples[i])
		var back: Vector3 = panel._pixel_to_world(px)
		if back.distance_to(samples[i]) > EPS:
			print("P1 FAIL:样本", i, " ", samples[i], " →px", px, " →back", back)
			quit(11 + i)
			return "done"
	print("P1通过: 5 个样本往返一致(官方正推 vs 手写反推)")
	return "p2"


## P2 jump_to:orbit_center 应被拔到目标,且不是靠直接赋值翻墙
func _jump_to_check() -> String:
	orbit_cam.jump_to(Vector3(5.0, 0.0, -4.0))
	var c: Vector3 = orbit_cam.get("orbit_center")
	if c.distance_to(Vector3(5.0, 0.0, -4.0)) > 0.01:
		print("P2 FAIL: jump_to 后 orbit_center=", c, " 期望 (5,0,-4)")
		quit(21)
		return "done"
	print("P2通过: jump_to(5,0,-4) 已把焦点拔到目标")
	return "p3"


## P3 平移兜底:跳向世界边界外,orbit_center 被 PAN_LIMIT=11.5 夹回
func _clamp_check() -> String:
	orbit_cam.jump_to(Vector3(40.0, 0.0, 0.0))
	var c: Vector3 = orbit_cam.get("orbit_center")
	if absf(c.x) > 11.5001 or not is_equal_approx(c.x, 11.5):
		print("P3 FAIL: 超界跳转未被夹回,orbit_center.x=", c.x, " 期望 11.5")
		quit(31)
		return "done"
	orbit_cam.jump_to(Vector3(-40.0, 0.0, -40.0))
	c = orbit_cam.get("orbit_center")
	if not is_equal_approx(c.x, -11.5) or not is_equal_approx(c.z, -11.5):
		print("P3 FAIL: 对角超界跳转未被夹回,orbit_center=", c)
		quit(32)
		return "done"
	print("P3通过: 超界跳转向外推被平移锁夹回 ±11.5")
	return "p4"


## P4 回归:第7课约束常量未被打回原形
func _regression_check() -> String:
	var pitch: float = orbit_cam.get("PITCH")
	if absf(pitch - 45.0) > 0.01:
		print("P4 FAIL: PITCH=", pitch, " 期望焊死 45")
		quit(41)
		return "done"
	# 正交投影:斜轴测(2.5D)的根基——无近大远小。透视=DK 味崩盘,必查
	var proj: int = orbit_cam.projection
	if proj != Camera3D.PROJECTION_ORTHOGONAL:
		print("P4 FAIL: projection=", proj, " 期望 ORTHOGONAL")
		quit(44)
		return "done"
	# ortho_size clamp:直接滚越界再滚回来,应停在上限/回到界内(正交下缩放旋钮是 size 不是 distance)
	orbit_cam.ortho_size = 100.0
	orbit_cam._unhandled_input(_wheel_down())
	if absf(orbit_cam.ortho_size - 16.0) > 0.01:
		print("P4 FAIL: size 上限未锁 16,=", orbit_cam.ortho_size)
		quit(42)
		return "done"
	orbit_cam.ortho_size = 0.1
	orbit_cam._unhandled_input(_wheel_up())
	if absf(orbit_cam.ortho_size - 4.0) > 0.01:
		print("P4 FAIL: size 下限未锁 4,=", orbit_cam.ortho_size)
		quit(43)
		return "done"
	# 写回相机体:改 ortho_size 后 _update_orbit 必须同步 size,否则滚轮改了没画面
	orbit_cam._update_orbit()
	if absf(orbit_cam.size - orbit_cam.ortho_size) > 0.01:
		print("P4 FAIL: size 未同步 ortho_size=", orbit_cam.ortho_size, " size=", orbit_cam.size)
		quit(45)
		return "done"
	print("P4通过: PITCH=45 焊死, 正交投影, ortho_size clamp [4,16] 归位+同步")
	return "done"


func _wheel_up() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP
	return ev


func _wheel_down() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	return ev