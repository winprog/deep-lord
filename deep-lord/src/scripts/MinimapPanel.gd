extends SubViewportContainer
## 段③第四段:小地图点击跳转面板。
## 职责边界:收自己地盘的点击 → 把像素换算成世界坐标 → 递命令给主相机的主入口。
## 不越权:世界怎么动(camera.jump_to)是相机的事,这里只做"意图→坐标"。

@onready var minimap_viewport: SubViewport = $MinimapViewport
@onready var minimap_cam: Camera3D = $MinimapViewport/MinimapCamera
@onready var main_cam: Camera3D = get_node("../../MainCamera")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		var world_pos := _pixel_to_world(event.position)
		main_cam.jump_to(world_pos)
		# 点在 UI 上的意图已被消费,不许再漏给主窗口底层处理
		accept_event()


## 反推:小地图像素 → 世界 XZ。
## 机制:正交=纯线性映射(缩放+平移),不需要射线。结构与推导一致:
##   ①比例尺 scale(px/世界单位)= 视口宽 / 相机 size(参数派生,不硬编码)
##   ②中心对齐:像素中心 ↔ 相机中心(世界原点)
##   ③方向翻译:屏幕右/下 = 相机 basis 拆解,穿小地图相机的鞋走进世界(同段②边缘滚动)
func _pixel_to_world(pixel: Vector2) -> Vector3:
	var scale := float(minimap_viewport.size.x) / minimap_cam.size
	var center_px := Vector2(minimap_viewport.size) * 0.5
	var offset_px := pixel - center_px
	var right := minimap_cam.global_transform.basis.x
	var up := minimap_cam.global_transform.basis.y
	return Vector3.ZERO \
		+ right * (offset_px.x / scale) \
		- up * (offset_px.y / scale)