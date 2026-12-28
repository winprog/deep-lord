extends CanvasLayer
## 工具栏:数据驱动按钮
## 机制只有一套(遍历数据表→画按钮→点选切换),数据全在 TOOLS 表里。

signal tool_selected(tool_id: String)

# 数据表:工具ID → 显示名。想加新工具,只需在这里加一行
const TOOLS := {
	"imp": "召唤小鬼",
	"box": "框选挖土",
	"pave": "铺领地板",
}

var _active_id := ""
var _buttons := {}


func _ready() -> void:
	_build_panel_ui()


func _build_panel_ui() -> void:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.position = Vector2(8, 8)

	var box := VBoxContainer.new()
	panel.add_child(box)

	for tool_id in TOOLS:
		var btn := Button.new()
		btn.text = TOOLS[tool_id]
		btn.toggle_mode = true
		btn.pressed.connect(_on_tool_pressed.bind(tool_id))
		box.add_child(btn)
		_buttons[tool_id] = btn


func _on_tool_pressed(tool_id: String) -> void:
	if _active_id == tool_id:
		# 再次点同一工具 = 放下工具,回到空手
		_active_id = ""
		_buttons[tool_id].button_pressed = false
		tool_selected.emit("")
		return
	_active_id = tool_id
	for btn_id in _buttons:
		_buttons[btn_id].button_pressed = (btn_id == tool_id)
	tool_selected.emit(tool_id)


func get_active_id() -> String:
	return _active_id