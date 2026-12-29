# 项目规则

## 环境事实（学生提供，勿重复询问）

- **Godot 可执行文件**:`/home/renxuelei/Downloads/software/linux/Godot_v4.8-stable_linux.x86_64`
  - 运行:直接调用该完整路径,如需 `${GODOT}` 指向它
  - 用法示例:`${GODOT} --headless --path /home/renxuelei/code/project/how-to-make-a-game/deep-lord --quit-after N`
- **项目目录**:`/home/renxuelei/code/project/how-to-make-a-game/deep-lord`
- **主场景**:`res://src/scenes/World.tscn`;渲染驱动 Forward Plus,stretch=canvas_items/aspect=expand

## 命令惯例

- 项目无包管理器(GDScript),运行时验证一律用 Godot headless
- 每课验收:`godot --headless --script` 退出码断言(见 courses/ 分堂档)