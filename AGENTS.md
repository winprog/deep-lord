# DeepLord — AI 项目记忆舱(续课手册)

> 本文件是 **AI 助手的记忆**。当你在新电脑/新会话接手这个项目时,先读它,再读 `COURSE.md`(教学档案)。
> 它让任何一台机器上的 AI 都能无缝接过课程,不用依赖上一轮对话的记忆。

---

## 0. 一分钟接手(先做这四步)

1. `git pull`(若有远程)
2. 用 Godot 4.8 打开 `deep-lord/project.godot`,按 **F5** 确认能运行
3. 通读本文件(拿当前位置、规矩、坑)
4. 通读 `COURSE.md`(拿全部教学历史与下一课计划)

> **Windows 新机?** 先照 `SETUP_WINDOWS.md` 从零装 Godot 4.8 + Git + SSH,装完再回到本节。

## 1. 项目是什么

- 3D 类《地下城守护者》建设游戏,Godot 4.8(Forward Plus 渲染 + Jolt 物理),GDScript
- 核心玩法:指挥小怪物挖土/铺地板 → 巢穴/练兵场房间 → 领主附身小鬼双视角
- **核心架构原则(雷打不动):逻辑层用 2D 格子数据,渲染层是 3D 表现,二者分离**
- 教学方式:**师徒制**。学生是转行的新手程序员,全材料用中文讲解;老师(AI)直接实现代码与场景,学生验收后提问、学习

## 2. 工程布局 & 运行

```
deep-lord/
├── project.godot          引擎配置(主场景 res://World.tscn)
├── World.tscn             主场景:SunLight + MainCamera + Dungeon + Imp
├── World.gd               输入指挥:点击屏幕→数学射线→定位格子→mark_dig(下单)
├── Dungeon.gd             地牢逻辑:12×12 数组管世界,状态机(土→待挖→空),订单队列, BFS寻路
├── Block.tscn             土块模板(1×1×1 棕色,144 个格子共用一份素材)
├── DigMarker.tscn         待挖标记(半透明黄罩,下单成功的视觉反馈)
├── Imp.tscn / Imp.gd      小鬼实体:取单→BFS沿路径移动→(加餐)挖土计时0.8s+土块渐缩
└── OrbitCamera.gd         轨道摄像机脚本(target 兜底找 ../Dungeon)
```

- 运行:Godot 编辑器 **F5**(脚本只在运行时生效,编辑器预览不动是正常的)
- 数据流:点击 → World.gd 数学射线与 y=0.5 面求交 → Dungeon.mark_dig(格子变待挖,挂黄罩,进队) → Imp.fetch_job 取单 → find_path BFS → 移动 → dig_at 挖空

## 3. 当前课程进度

| 课次 | 状态 |
|---|---|
| 第0课 项目初始化(3D 场景+光照+土块) | ✅ 已完成(提交 b116d97) |
| 第1课 摄像机轨道控制(OrbitCamera) | ✅ 已完成(提交 901a75d) |
| 文档 课程档案 COURSE.md | ✅ 已完成(提交 61ad17b) |
| 文档 AI续课手册 AGENTS.md | ✅ 已完成(提交 756ddd9) |
| 第2课 地牢第一铲(12×12方格+点击挖土) | ✅ 已完成(提交 95f2285) |
| 第3课 指挥权与执行权分离(状态机下单+订单队列+小鬼BFS寻路) | ✅ 已完成(提交 6e243d8) |
| 第3课+加餐 小鬼挖土有过程(开凿计时+土块渐缩,学生手感反馈) | ✅ 已完成(提交 cde9b0) |

> 下一课方向:搬运体系(未来拼图)、多小鬼并发、框选一片下单(COURSE.md 第2课"设计对话"里埋的思考题)

## 4. git 纪律(学生明确要求的版本机制)

- **每课必提交**,提交信息格式:`第N课:标题 — 说明`
- git 身份已固定为:dl-student `<student@example.com>`(本仓库级配置,勿改全局)
- `.godot/` 缓存已忽略;脚本 `.uid` 文件(资源身份证)必须提交,勿删勿忽略
- **远程仓库已配置**:origin → `git@github.com:dl-student/deep-lord.git`,提交前先 `git pull`(有冲突先解决再提交)
- 未推送时可用 `git commit --amend` 并入上一课;已推送后禁止改写历史

## 5. 已踩的坑(遇到症状直接对号入座)

- **“脚本不生效/编辑器里不动”**:脚本只在 F5 运行后生效,编辑器预览不动是正常的
- **“鼠标事件能收到但 is_mouse_button_pressed 恒为 false”**:Linux 下的坑。必须用 `event.button_mask & MOUSE_BUTTON_MASK_LEFT` 判断拖动,不能用全局 is_mouse_button_pressed
- **“@export node 引用为 null”**:此环境里 export 的节点属性不自动连通。对策:在 `_ready` 里 `if target == null: target = get_node_or_null("../Dungeon")` 自兜底(第1课是 ../DirtBlock,第2课起换 Dungeon)
- **“Cannot infer the type of cell”**:`var cell := dungeon.world_to_cell(hit)` 里 dungeon 是动态类型,引擎推断不出返回类型。对策:显式 `var cell: Vector2i = ...`。跨脚本/动态类型返回值,别赌推断
- **“报错对不上当前文件”**:是编辑器缓存了旧编译结果。对策:`Project → Reload Current Project` 或重启编辑器,旧红字是历史日志,看最新一次 F5 的结果
- **调试大法**:加 `print()` 分层打印(输入层/数据层/引用层),像修水管逐节排查;发现问题后记得移除调试打印
- **E2E 自动验收**:`godot --headless --script res://xxx.gd` + `SceneTree._process` 模拟下单,帧到后断言格子终态定退出码(quit(0/非0))。headless `--script` 下 res:// 写文件不可靠,改用退出码断言
- **信任问题**:学生不接受未经确认的物体位置修改。改任何可见状态先声明、验证、再动手;用 git 佐证。

## 6. 教学流程规范(每课固化的循环)

1. 老师讲解本课概念与代码(中文,讲清为什么)
2. 老师实现 → 语法检查(可用 `godot --headless --check-only --script <文件>`)
3. 学生 F5 验收;有问题按第 5 节对号排查
4. 学生提问 → 老师回答并沉淀进 `COURSE.md` 的“问题总结”
5. 本课完成 → `git commit` + 更新 `COURSE.md` 里程碑表

## 7. 换电脑续课操作手册(学生版流程图)

**现在能做的(本机内安全):**
- 所有教学产物都已进 git,换会话、换目录、甚至换了项目文件夹,`git log` 都能捞回历史

**真正换电脑(已完成):**
- 远程仓库已配好:`origin → git@github.com:dl-student/deep-lord.git`
- **Windows 从零安装:** 照 `SETUP_WINDOWS.md`,先装 Git + Godot 4.8 + 配 SSH,再继续
- 新电脑换机三步:
```
1. 新电脑生成 SSH key & 绑定 GitHub 账号(或用 https + token)
2. 新电脑:git clone https://github.com/dl-student/deep-lord.git 或 git@github.com:dl-student/deep-lord.git
3. 读 AGENTS.md + COURSE.md → 按第 0 节四步接手
```

> 已完成:远程 push 已通过 `git push -u origin master` 建立跟踪;换机后新电脑直接 `git pull`/`git clone` 即可。