extends RefCounted
## 事件日志总闸:给"订单 → 小鬼"这条流水线装一台可开关的录音机。
##
## 为什么要有它:只看结果(d= p= cl= pv= pk=)分不清"没下单 / 下单没人领 /
## 鬼被别的事占住了"。把【下单 → 认领 → 完成 / 撕单】这条链上的每个离散事件
## 按帧号打出来,一眼看出是谁在哪一步把活卡住了。
##
## 开关(任选其一,默认关):
##   1) 命令行:godot --headless --path . --script res://tests/xxx.gd -- --trace
##   2) 环境变量:DEEPLORD_TRACE=1
##   3) 代码里:Trace.enabled = true
##
## 纪律:只记离散事件,不记每帧的位置/进度——逐帧快照归探针脚本自己打。
## 关着时每个事件只多一次函数调用 + 一个 bool 判断,不碰每帧热路径,性能可忽略。

static var enabled: bool = (
	OS.get_environment("DEEPLORD_TRACE") == "1"
	or "--trace" in OS.get_cmdline_user_args()
)

static func event(scope: String, msg: String) -> void:
	if not enabled:
		return
	print("[%s|F%d] %s" % [scope, Engine.get_process_frames(), msg])