---
name: "teaching-verify"
description: "验收与回归:headless E2E 退出码断言(`godot --headless --script`)、回归全家桶零回归、`--check-only` 语法检查、F5 实测运行时健康;退出码是唯一硬证据。触发:任何实现/重构完成后、归档提交前,或学生要求\"验证一下\"时;复习阶段也用它做双守卫。"
---

# 验收与回归(退出码定生死)

## 命令姿势(单一事实源:project_rules.md,此处只摘可执行姿势)

- 同步模式别碰长命令:`godot --headless` 一律**异步 + 日志重定向**,轮询读 /tmp 日志收尾,不信终端窗
- **断言走退出码**,headless 下 res:// 写文件不可靠
- 新改/新增脚本逐一过 `--check-only` 语法检查

## 验收脚本全家桶(本仓库现状,随课增长)

- 回归基线:`_lesson4_check / _lesson5_check / _diag_work / _diag_two_imps / _diag_parallel / _diag_marker_zgap`
- 第6课新验收:`_diag_pave`(铺地全链路七阶段)/ `_diag_balance`(挖铺配比)/ `_diag_floor_scene` / `_diag_plane_uv`
- 新功能遵循「验收先行」:先写会挂的验收(红)→ 实现 → 变绿 → 重构(D2);验收脚本=行为规格书,零依赖不引 GUT
- **出红时持枢(引鬼谷子)**:偶发红先如实记 gap(现象/疑因/处理决定)存档,不猜着改、不糊绿;修复必须有统计依据(连跑≥10次),只动验收口径、不动机制
- **别替他修(引晦庵朱熹)**:他每修一个 bug 就是穷了一回事的理——验收红了,给判据、给方向,手交回学生自己修;你替他修,他的"格物"就没了

## 全部 E2E 断言模板(照此驱动 _process)

```
var _frame := 0
func _process(_delta):
    _frame += 1
    ...阶段断言...
    if 失败: print("阶段X FAIL"); quit(1)
    if 全绿: quit(0)
```

## 完成标准

- 本次新增验收 + 回归全家桶**全部 EXIT=0**(日志末尾 EXIT=0 才算绿)
- F5 实跑验运行时健康(脚本只在游戏运行时生效,编辑器预览不动是正常的)
- 有失败 → 回到对应实现阶段修,不许带着红进 `teaching-archive`

## 排练节奏

一次只跑一个脚本、读完一条日志再动下一个。学生要求看现象时,用 F5 实跑,headless 结果讲给学生听但别当"演示"。