# DeepLord — 师徒共建课程档案

> 目标:用 AI(师徒模式)从零开发一款 Godot 4.7 3D 版《地下城守护者》(Dungeon Keeper-like)游戏。
> 学生:转行程序员。老师:具备深度 AI 辅助开发能力的专家。
> 本文件是**课程唯一教材 + 进度存档**,每一课都必须更新它并提交 git。

---

## 一、项目总览

| 项目 | 内容 |
|---|---|
| 项目名 | DeepLord(深领主) |
| 引擎 | Godot 4.7.2(Forward Plus 渲染 + Jolt 物理) |
| 身份 | git 提交人固定为 dl-student `<student@example.com>`(课程级配置) |
| 语言 | GDScript(仅熟悉场景/节点即可上手) |
| 游戏类型 | 3D 俯视角地牢领主模拟,类《地下城守护者》 |
| 核心玩法(最终) | 指挥小怪物铺地板/挖土 → 巢穴/练兵场等房间 → 领主附身小鬼双视角 |
| 逻辑层约定 | **逻辑用 2D 格子数据,渲染用 3D 表现,二者分离**(后文反复强调) |
| 换机指南 | 换 Windows 机器开发?先读 `SETUP_WINDOWS.md`(安装 Godot 4.7.2 + Git + SSH 全流程) |

## 二、工程结构与运行

- 项目根:`deep-lord/`(Godot 工程目录)
- 启动场景:`res://World.tscn`(project.godot 里的 run/main_scene)
- 主场景结构:

```
World (Node3D)
├── SunLight (DirectionalLight3D)    平行光,light_energy=1.5
├── MainCamera (Camera3D)            挂载 OrbitCamera.gd,target=../DirtBlock
└── DirtBlock (MeshInstance3D)       棕色 BoxMesh,位置 (5, 0, 0)
```

- 运行方式:在 Godot 编辑器按 **F5**(注意:脚本只在游戏运行时生效,编辑器预览里不动)

## 三、版本机制(git 纪律)

**规则:每一课结束必提交,信息格式 `第N课:标题 — 说明`。**
- `.godot/` 缓存目录已加入 `.gitignore`,不进版本库
- 脚本同名 `.uid` 文件是 Godot 的资源“身份证”,必须提交(勿删)
- 常用命令:

```bash
git status                 # 看改动
git diff                   # 看具体改了什么
git add <files>
git commit -m "第N课:..."  # 提交
git log --oneline          # 看历史
```

| 提交 | 课次 & 说明 |
|---|---|
| `b116d97` | 第0课:项目初始化 — 3D场景(摄像机+平行光+土块) |
| `901a75d` | 第1课:给摄像机装上旋转方向盘(OrbitCamera)— 修复鼠标检测 & target自保兜底 |
| `61ad17b` | 文档:建立课程档案 COURSE.md(第0/1课教学+问题+里程碑) |
| `756ddd9` | 文档:建立AI续课手册 AGENTS.md(记忆舱/进度/坑位/换机流程) |

---

## 四、第 0 课《项目初始化》

### 教学内容
- Godot 4.7 3D 工程骨架:Node3D 根、Camera3D、DirectionalLight3D、MeshInstance3D
- 场景文件(.tscn)是文本格式,可直接阅读/编写
- Mesh(形状:BoxMesh…) vs Material(外观:StandardMaterial3D 的 albedo 颜色)的区别
- 场景三要素:节点(骨架)、资源(皮肤)、脚本(灵魂)
- `.gitignore` 配置与首次 git 提交

### 学生问题总结(当时的疑惑 → 答案)
1. **“F5 只能看到黑块,是不是没设置光照?”** → 对,加了平行光(SunLight)就亮了。3D 无光即黑。
2. **“土块的位置、整体观感小了一点,数值是固定大小吗?”** → DirtBlock 始终在原点,数值由 BoxMesh 尺寸固定;观感大小取决于摄像机距离,不是方块本身变了。
3. **“你是不是调了物体的位置?”** → 经 git 验证,没有;增加版本机制正是为终结这类“说不清”的信任问题。

---

## 五、第 1 课《摄像机轨道控制(OrbitCamera)》

### 教学内容
- `@export var target: Node3D`:暴露给编辑器的节点引用属性(设计上由场景文件注入)
- `_unhandled_input(event)`:Godot 每帧把未消费输入回调到这里
- `event.relative`:鼠标本次移动量(像素),x 为横向、y 为纵向
- 极坐标 → 笛卡尔:`horizontal = distance * cos(pitch)`,`offset` 按 sin/cos 算绕圈位置
- `look_at(target, Vector3.UP)`:让相机永远注视目标
- `clamp()` 限制俯仰角范围,防止翻转到地下
- **轨道相机最终代码**(关键,第 2 课会沿用):

```gdscript
extends Camera3D

@export var target: Node3D

var distance := 8.0
var pitch := 30.0
var yaw := 0.0

const MIN_PITCH := 5.0
const MAX_PITCH := 89.0

func _ready() -> void:
	if target == null:
		target = get_node_or_null("../DirtBlock")   # 防御性编程:export 自动连线靠不住,自己兜底
	_update_orbit()

func _unhandled_input(event: InputEvent) -> void:
	var left_down := event is InputEventMouseMotion and bool(event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if event is InputEventMouseMotion and left_down:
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
```

### 学生问题总结(关键坑位回顾)
1. **“脚本程序运行时才执行吧?”** → 对!脚本只对“运行起来”的游戏生效,编辑器预览是另一套相机。(第 1 次“转不动”真相之一)
2. **“是不是少步骤了?还不动。”** → 不是步骤,是**两处隐藏坑**叠加(见下)。
3. **“godot 是不是要做项目设置才能捕捉鼠标?”** → 不是设置问题。本机 Linux 下 `Input.is_mouse_button_pressed()` 不可靠(日志一直报 false),改用 `event.button_mask & MOUSE_BUTTON_MASK_LEFT` 后事件状态恢复正确。(第 2 次“转不动”真相)
4. **“设置了 target 为什么还要改程序?”** → `@export` 的自动连线本轮实际失效(target 启动为 null),靠 `print` 侦探在现场抓到。**配置可能丢,程序兜底永远生效**——防御性编程铁律。
5. **“再提交一次,还是并进上一提交?”** → 未推送远程 → `git commit --amend` 并入,一课一提交、历史干净;已推送远程则**只能新提交**。

### 调试方法论(本课最大资产)
**“水路检修”分层打印法**:分别打印 [输入层:事件是否到 / 数据层:关键变量 / 引用层:target 是否 null],像修水管逐节排查。本次靠它锁定了:输入正常 → 计算正常 → 唯独引用层断掉。

---

## 六、第 2 课预告(待完成)

**目标:《地牢第一铲》—— 12×12 土块矩阵 + 点击挖土**

- [ ] 3.1 用 for 循环生成 12×12 格子地牢(熟悉 Array、坐标数学)
- [ ] 3.2 射线检测(Raycast):从摄像机射一根看不见的线,判断点中哪个土块
- [ ] 3.3 场景实例化:做“土块模板”批量复制,而不是逐个手搓
- [ ] 3.4 运行时刻世界:点击后删除对应土块(铺地板的前置)
- 思考题:为何“144 个小节点”不是最优解?挖到 10000 块怎么会卡?
  提示搜 Godot 的 `TileMap` 与 `MultiMesh`。

---

## 七、学习里程碑打卡

| 课次 | 主题 | 成果 | git |
|---|---|---|---|
| 第0课 | 初始化 | 跑的起来的 3D 场景 | `b116d97` |
| 第1课 | 轨道相机 | 可拖动旋转缩放视角 | `901a75d` |
| 第2课 | 地牢网格+挖土 | (待完成) | - |

> 提示:每学完一课,回来更新这张表,顺便 git commit,养成肌肉记忆。