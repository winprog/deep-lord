extends Camera3D
## 小地图第二视角:共享主世界的正交相机,从地形正上方"拍照"。
## 底图层只拍地形(visibility_layer 由 Dungeon 各物体定性),单位/决策点交给上面的符号层。


func _ready() -> void:
	# 对准 Dungeon 中心 = 世界原点(格子网格中心经 _cell_to_local 还原到 0)
	var center := Vector3.ZERO
	global_position = center + Vector3(0, 20.0, 0)
	# 正上方俯视时,up 不能与视线平行(否则叉积崩塌)——用 z 轴当头顶方向
	look_at(center, Vector3(0, 0, -1))