# DeepLord — Windows 换机安装说明

> 适用:把开发环境从 Linux 换到 Windows 的电脑时,照着这份文档从零安装到能跑。
> 本项目(B)方案:Godot 4.8 + GDScript + Git,开发要求与 Linux 完全一致,**缺一不可**。
> 装完后新电脑续课:读本文件 → 按 `AGENTS.md` 第 0 节四步接手课程。

---

## 0. 一句话总览

Windows 上需要安装 3 件事 + 2 项配置:

| 序号 | 装什么 | 用途 | 版本要求 |
|---|---|---|---|
| 1 | GitHub 账号 | 拉取代码、续课 | winprog 账号 |
| 2 | Git for Windows | 版本管理 | 任意较新版本 |
| 3 | Godot 4.8 | 游戏引擎(标准版,不用 .NET 版) | **4.8 stable**(必须与项目一致) |
| 4 | SSH 密钥 | 让 GitHub 认识这台新电脑 | 程序自动生成 |
| 5 | 克隆项目 | 把课程档案搬到新电脑 | `git clone` |

> 注意:Godot 必须装 **4.8 stable**,不要装 4.6/4.7 等其他版本。
> 项目锁定 4.8(见 `project.godot` 的 `config/features`),版本不符会打不开或行为不一致。

---

## 一、安装 Git for Windows

1. 打开官网:https://git-scm.com/download/win
2. 点 “64-bit Git for Windows Setup” 下载,双击安装
3. 一路 Next,但注意这几个选项:
   - **Select Components**:勾选 “Git Bash Here / Git GUI Here”(把 Git Bash 装进右键菜单)
   - **默认分支名**:保持 `master`(可选,推荐与项目默认分支一致即可)
   - 其余全部默认,直到 Finish
4. 验证:在任意文件夹右键 → “Git Bash Here”,输入:

```bash
git --version
```

能看到版本号即成功。

---

## 二、生成 SSH 密钥并绑定 GitHub

SSH 密钥 = 这台新电脑进入 GitHub 的“通行证”。生成是一次性的,生成后复制到 GitHub 即可。

1. 打开 **Git Bash**(开始菜单搜 “Git Bash”)
2. 生成密钥(邮箱用你的 GitHub 邮箱 xuelei77@hotmail.com):

```bash
ssh-keygen -t ed25519 -C "xuelei77@hotmail.com"
```

- 回车三次即可(不设密码;若设密码,则以后每次 push 都要输)
3. 查看公钥(公钥是**可以公开**的,私钥永远不要发出去):

```bash
cat ~/.ssh/id_ed25519.pub
```

4. 复制输出的一大串内容
5. 打开 GitHub → 右上角头像 → **Settings → SSH and GPG keys → New SSH key**
   - Title 随意,如 `winprog-Windows`
   - Key:粘贴刚复制的内容
6. 测试是否绑定成功:

```bash
ssh -T git@github.com
```

看到 `Hi winprog! You've successfully authenticated` 即成功。

---

## 三、安装 Godot 4.8(标准版)

1. 打开 Godot 官方下载页:https://godotengine.org/download/
2. 选 **Windows → Standard (Standard / 标准版)**,不要选 .NET 版:本项目全程用 GDScript,不需要 C#/.NET
   - 若官网已下架 4.8,去 https://godotengine.org/download/archive/ 找
3. 下载后得到一个 `Godot_v4.8-stable_win64.exe.zip`,解压
4. 把解压出的 `Godot_v4.8-stable_win64.exe` 放到固定目录(如 `D:\GameTools\Godot\`),双击即可启动
   - 不需要“安装向导”,exe 本身就是完整编辑器
5. 首次打开会进入 **项目管理器(Project Manager)**

---

## 四、克隆课程项目

在 Git Bash 中,进入想放项目的目录,克隆整个课程仓库:

```bash
cd /d/GameTools        # 举例:Git Bash 里 Windows 的 D:\ 写作 /d/
git clone git@github.com:winprog/deep-lord.git
```

如果 SSH 通道不通(公司网络挡 22 端口),可用 HTTPS 代替:

```bash
git clone https://github.com/winprog/deep-lord.git
```

> 之后每次提交都会用到这个仓库。**务必只用 SSH 或 HTTPS 其中一种方式,别混用**(git 会因 origin 地址不一致冲突)。

克隆完成后:

- 项目代码在 `deep-lord/` 子目录
- `AGENTS.md`(AI 记忆舱)、`COURSE.md`(教学档案)、`SETUP_WINDOWS.md`(本文件)在仓库根目录

---

## 五、用 Godot 打开项目

1. 项目管理器 → **Import(导入)** → 找到 `deep-lord/project.godot` → 打开
2. 项目管理器列表中会出现 “DeepLord”,点击 → **Edit(编辑)**
   - 若提示引擎版本不符,请核对第三步的版本是否真的是 4.8
3. 进入编辑器后按 **F5** 运行:
   - 应看到一个棕色土块,按住鼠标左键拖动画面绕土块旋转,滚轮缩放
   - 这就是第 0/1 课成果的验收标准
4. 首次打开会自动生成 `.godot/` 缓存目录(已被 `.gitignore` 忽略,**无需提交、无需关心**)

---

## 六、Windows 特有注意事项(比 Linux 多留三个心眼)

1. **渲染驱动已内置**:`project.godot` 已配置 `rendering_device/driver.windows="d3d12"`,
   Windows 上会自动用 Direct3D 12,无需手动调驱动。
2. **显卡过老导致黑屏/花屏**:若 F5 画面异常,去
   `项目设置 → Rendering → Renderer` 把 **Forward+** 临时换成 **Mobile** 或 **Compatibility** 验证(记得改回后提交 git 别乱保留配置改动)。
   或加启动参数 `--rendering-driver opengl3` 试跑。
3. **路径别带中文/空格**:项目放在如 `D:\GameTools\deep-lord`,避免出现 `C:\用户\我的游戏\演示项目` 这类路径(Godot 偶尔在含特殊字符路径下抽风)。
4. **杀毒软件拦截**:首次运行 Godot/Git 免费版若被杀软拦,加入白名单(一般不会发生)。

---

## 七、换机后立刻做(验收清单)

```bash
git status          # 应干净,与远程同步
git log --oneline   # 应能看到第0课~最新的全部提交
```

- 基础游戏验收:F5 能看到土块 + 相机能拖转缩放 ✅
- 打开 `AGENTS.md` 通读(拿当前位置、规范、已踩坑)
- 打开 `COURSE.md` 通读(课程总档:课程地图+里程碑);要看某一课教学细节,去 `courses/` 对应该课的分堂档读
- 继续上课时,本文件放入 `.trae` 规则或直接参照 AGENTS.md 流程

全部通过 → 新电脑正式“毕业上岗”,无缝接续第 N 课 🎉