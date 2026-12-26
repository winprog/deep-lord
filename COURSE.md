# DeepLord — 师徒共建课程档案

> 目标:用 AI(师徒模式)从零开发一款 Godot 4.8 3D 版《地下城守护者》(Dungeon Keeper-like)游戏。
> 学生:转行程序员。老师:具备深度 AI 辅助开发能力的专家。
> 本文件是**课程唯一教材 + 进度存档**,每一课都必须更新它并提交 git。

---

## 〇、教学方法 —— 这段话是课程的"灵魂"

> 老师也可以犯错。第3课被学生指出"只写代码、只让观察、教学太弱"后,归纳出的铁律如下。

**这门课不是"让 AI 写代码 + 学生看结果",而是"老师教会学生写"。** 缺一不可的三件套:

1. **讲解**:每一段代码前,先生动讲清"为什么做、为什么这么设计";代码里不允许有学生没读懂就翻过去的行
2. **提问**:老师答不上来也要追学生"你觉得为什么";学生答完,老师必须说清"你为什么这么想是对的/错在哪儿"
3. **动手**:F5 验证是手段,最后必须让学生用自己的话总结"看见了什么 → 背后是哪个机制"

**师生契约**:
- 老师:永远不跳过讲解;实施"一步一讲、讲完再写";提问多于演示;记住学生的每一问(都进"问题总结")
- 学生:随时打断问"为什么";答错没关系,答错的地方正是教学最有价值的地方;可以要求老师慢下来、重讲
- 内容节奏:一节课一个主题;推荐"正课"+"加餐"分离,加餐是学生反馈引出的扩展,单独提交单独归档
- **预告契约**:每课收尾,老师必发"下一课预告卡"(选题/痛点/新机制/衔接);学生有权改选方向。开课前你们都知道路在哪

> 详细自查见 AGENTS.md 第 6 节"教学流程规范"(含禁红令)。

---

## 一、项目总览

| 项目 | 内容 |
|---|---|
| 项目名 | DeepLord(深领主) |
| 引擎 | Godot 4.8(Forward Plus 渲染 + Jolt 物理,2026-12-10 由 4.7.2 升级而来) |
| 身份 | git 提交人固定为 dl-student `<student@example.com>`(课程级配置) |
| 语言 | GDScript(仅熟悉场景/节点即可上手) |
| 游戏类型 | 3D 俯视角地牢领主模拟,类《地下城守护者》 |
| 核心玩法(最终) | 指挥小怪物铺地板/挖土 → 巢穴/练兵场等房间 → 领主附身小鬼双视角 |
| 逻辑层约定 | **逻辑用 2D 格子数据,渲染用 3D 表现,二者分离**(后文反复强调) |
| 换机指南 | 换 Windows 机器开发?先读 `SETUP_WINDOWS.md`(安装 Godot 4.8 + Git + SSH 全流程) |

## 二、工程结构与运行

- 项目根:`deep-lord/`(Godot 工程目录)
- 启动场景:`res://World.tscn`(project.godot 里的 run/main_scene)
- 主场景结构(第 2 课起):

```
World (Node3D)                        挂载 World.gd(点击→射线的指挥官)
├── SunLight (DirectionalLight3D)    平行光,light_energy=1.5
├── MainCamera (Camera3D)            挂载 OrbitCamera.gd,target=../Dungeon
└── Dungeon (Node3D)                 挂载 Dungeon.gd:12×12 逻辑数组 + 批量实例化 144 块 Block
```

- 数据流:`点击屏幕 → World.gd 数学射线与 y=0.5 面求交 → world_to_cell 定位格子 → Dungeon.dig_at 改数组+删方块`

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
| `95f2285` | 第2课:地牢第一铲 — 12×12逻辑数组+模板实例化+数学射线挖土 |
| `aa87a17` | 文档:第?课归档 — 课程档案更新教学内容/问题总结/里程碑,记忆舱同步进度与坑位 |
| `5d35d79` | 环境:Godot 升级 4.7.2 → 4.8(Windows 换机安装;项目 features 锁定 4.8,脚本实测运行健康) |
| `2180dc8` | 文档:回填环境升级提交 hash 至课程档案 |
| `6e243d8` | 第3课:指挥权与执行权分离 — 状态机(土→待挖→空)+订单队列+小鬼BFS寻路 |
| `cde9b0` | 第3课+加餐:小鬼挖土有过程 — 开凿计时0.8s+土块渐缩(学生手感反馈) |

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
		target = get_node_or_null("../Dungeon")   # 第2课起兜底改为 Dungeon(原 DirtBlock 已退役)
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

## 六、第 2 课《地牢第一铲》✅

**目标达成:12×12 土块矩阵 + 点击挖土(挖土与转镜头互不冲突)**

### 教学内容
- **双层架构**:逻辑层用二维数组 `_grid`(一维 `PackedInt32Array` 存 12×12),渲染层用 3D 方块,二者分离——DK 级规模的根基
- **场景模板 + 批量实例化**:`Block.tscn`(1×1×1 BoxMesh)作为模板,`for` 循环 `instantiate()` 144 次,共享材质资源;杜绝"逐个手搓 144 个节点"
- **坐标数学**:

```gdscript
# 格子坐标 → 世界坐标(XZ 平面为格子面)
func _cell_to_local(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - (GRID - 1) / 2.0, 0.5, cell.y - (GRID - 1) / 2.0)

# 世界坐标 → 格子坐标(点击命中的关键反算法)
func world_to_cell(world_pos: Vector3) -> Vector2i:
	var local := to_local(world_pos)
	return Vector2i(floori(local.x + GRID / 2.0), floori(local.z + GRID / 2.0))

# 挖格子:数组置 0 + 方块退场,两步同步
func dig_at(cell: Vector2i) -> void:
	if not is_diggable(cell): return
	_grid[cell.y * GRID + cell.x] = EMPTY
	var block = _blocks.get(cell)
	if block: _blocks.erase(cell); block.queue_free()
```

- **数学射线(不建物理碰撞体)**:`World.gd` 用 `project_ray_origin` + `project_ray_normal` 从摄像机射出向量,只与 y=0.5 平面数学求交,算落点反推格子——10000 块也不卡的关键思路
- **拖动/点击冲突消解**:`_press_pos.distance_to(event.position) < MAX_DRAG_DIST(5px)` 判定"是点击"才挖土,按住拖动交给镜头旋转

### 学生问题总结(关键坑位)
1. **“游戏里不是放下小鬼、选中土地才挖么?”**(灵魂问题,已带入下一课)— 见"设计对话"一节
2. **类型推断陷阱**:"`Cannot infer the type of cell`"报错。病根:`var cell := dungeon.world_to_cell(hit)` 里 `dungeon` 是动态类型,引擎无法推断返回值类型。药方:显式钉死 `var cell: Vector2i = ...`。**跨脚本调用、返回值来自动态类型时,宁可显式写类型,不赌推断**
3. **缓存残留假报错**:报错文本与当前文件行为不符时 → 是编辑器旧编译缓存,`Project → Reload Current Project`(或重启编辑器)后重新 F5 即可,输出面板旧红字是历史日志

### 调试方法论
- 三脚本全过 `godot --headless --check-only --script`,再 `--quit-after 5` 实跑验证运行时健康
- 每课固定三连:F5 验收 → 提问沉淀 → 提交归档

### 设计对话(学生最亮的一问)
学生指出:“DK 是放下小鬼→选中土地→才挖”。老师详解:
- **指挥权与执行权分离**是 DK 的灵魂——玩家只划地命令,小鬼负责寻路/挖土/搬运
- **本课先铺“神经”**:点击定位格子的整条链路(屏幕→射线→格子→改数组),正是未来给小鬼下指令的同一套神经。地基不打,小鬼不知道该站哪个格子
- **未来拼图**:指令层(点击只做"待挖"标记,格子状态 土→待挖→空)→ 小鬼实体 + 寻路 → 搬运
- 回抛思考题:**框选一片 vs 单格点击**的手感差异(性能考点);**小鬼走过去靠什么机制**(地图网格上求最近路 = 寻路)

---

## 七、第 3 课《指挥权与执行权分离》✅

**目标达成:点击只下单(土→待挖→空 状态机)→ 小鬼取单 → BFS 寻路 → 到点挖土**

> 分两次提交完成:
> - `6e243d8`(正课):状态机 + 订单队列 + 小鬼实体 + BFS 寻路
> - `cde9b0`(加餐):挖土计时 0.8s + 土块渐缩(学生手感反馈引出)

### 教学内容
- **指挥权与执行权分离(DK 灵魂)**:玩家只下指令,小鬼执行。点击不再是"挖土",而是"把这块土挂单"——为未来的框选、搬运、房间留出扩展空间
- **格子状态机**:`DIRT(1) 土 → QUEUED(2) 待挖 → EMPTY(0) 空`。待挖是"订单已下单但未执行"的中间态,支撑"大范围挂号、多个执行者排队"的场景
- **订单队列**:`_dig_orders: Array[Vector2i]` FIFO(先进先出)——先下单先干,不管远近(`fetch_job` 从队头找第一个可达订单,`remove_at` 取走)
- **BFS 寻路(`find_path`)**:从当前格向 4 邻域扩散,`visited` 去重、`prev` 记父节点,搜到终点后回溯重建路径。特点是找**最早到达**(不走对角线),天然"最短路"
- **小鬼自动机(Imp.gd)**:`_process` 每帧按状态分发——待命(_try_take_job)→ 寻路移动(_move_along_path)→ (加餐)挖土(_tick_dig);一个 `_busy` 标志防止并行干活
- **"可达"的判定**:目标格的**邻居里有一格 EMPTY** 才可达(approach = 最近可走邻居);BFS 找不到路径 → 该单跳过,小鬼原地待命
- **越界即墙**:`_is_walkable` 把 12×12 边界外判为不可走,小鬼活动范围锁死在棋盘内
- **待挖视觉反馈**:`DigMarker.tscn` 半透明黄色罩子(`_show_marker`/`_hide_marker`),"下单成功"一眼可见
- **动态类型返回值必须显式**:`var job: Dictionary = dungeon.fetch_job(...)` —— dungeon 未定型,`.fetch_job` 返回值推断不出,必须显式钉死类型(第2课坑位的延续)

### 学生问题总结(本课灵魂)
1. **“小鬼挖土应该有时间的,土要变小,咱们太快了”**(加餐起点)→ 原来"到点即消失"丢失了 DK 的"干活过程感"。改造:小鬼到土块旁进入挖土态,0.8s 内土块 scale 渐缩到消失。设计取舍:过程感 > 瞬时结算
2. **“小鬼不管远近,只看时间,先下单先挖”** → 对,FIFO 队列的规则。E2E 实测验证:连点两块,先挖先点的那块
3. **“最外层它不会绕,只能在 12×12 空间内活动,外部彻底不通”** → 正确!`_is_walkable` 越界返回 false——边界外是墙,不是虚拟跑道
4. **“有坑就能通过,不管在哪儿”** → 对!应急注:挖出的空地(EMPTY)即路。孤悬在土中的格永远不可达
5. **"咱们是不是与时俱进的课程,随着沟通会增加内容、改变路径?"** → 是!师徒制下文档是"路标"非"铁轨",新问题/新想法会牵引新内容(挖土加餐就是活例)。但改课纲要郑重:先归档正课、再加新节的顺序不能乱
6. **"老师只写代码不给讲、只让观察,教学太弱?"**(第3课收官前的灵魂拷问)→ **是,老师错了**。当即立规:教学三件套(讲解→提问→动手)+ 禁红令,写入 AGENTS.md 第6节与 COURSE.md 第〇节。今后每段代码前必讲解、每步必开放式提问、验证后必让学用自己的话小结机制

### 调试方法论(本课新添)
- **E2E 自动验收(SceneTree 脚本)**:`--script` + `SceneTree._process` 模拟下单,指定帧数后断言格子终态(EMPTY=0)定退出码。多阶段多状态机时,比纯 F5 人手验更快更准
- **headless 文件输出坑**:res:// 写文件在 `--script` 模式不可靠 → 改用**退出码断言**(quit(0/非0)),输出不落盘也能验收

### 下一课预告卡(本课收尾立规首份)
- **第4课(老师默认选定方向)**:**多小鬼并发** —— 队列已就绪,但"一个执行者"无法体现指挥价值;给第二、第三只小鬼,观察多工人争抢订单、各走各路的"系统涌现"
- **为什么先上它**:它直接承接第3课刚建好的"订单队列+BFS寻路"地基,不加新系统量;先让"指挥"真的热闹起来,人口感强、成就感直观
- **衔接**:框选一片下单、搬运体系 → 都是后续课,完整规划见**教案文档 LESSON_PLAN.md**(想偷读请自便,不催你)
- **待学生确认**:按新规,预告默认只给一个方向;你如想插队其他题,说一声就改

---

## 八、学习里程碑打卡

| 课次 | 主题 | 成果 | git |
|---|---|---|---|
| 第0课 | 初始化 | 跑的起来的 3D 场景 | `b116d97` |
| 第1课 | 轨道相机 | 可拖动旋转缩放视角 | `901a75d` |
| 第2课 | 地牢第一铲 | 12×12地牢+挖一格土 | `95f2285` |
| 环境 | Godot 升级 4.8 | 换机 Windows,引擎 4.7.2→4.8,项目锁定 4.8 | `5d35d79` |
| 第3课 | 指挥权与执行权分离 | 点击下单+小鬼BFS寻路执行挖土 | `6e243d8` (+加餐 `cde9b0`) |

> 提示:每学完一课,回来更新这张表,顺便 git commit,养成肌肉记忆。