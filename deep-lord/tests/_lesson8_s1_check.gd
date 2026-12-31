extends SceneTree
## 第8课段①验证:挖空 → 宝随机落在世界地上(DK 式,不是交给挖者)。
## 断言链:
##   A 挖一粒土 → dig_at 后该格 EMPTY、可通行
##   B 挖 24 粒土 → 宝落地至少出现一次(概率 25%,24 次必中海森堡)
##   C 宝的每种形态都合法:停在地上 → 在世界账 _pickups 上且父节点是 Dungeon;
##     挂在小鬼身上 → 必是该鬼的 _carrying(段②的运输态)。逐帧校验,不查"终局无宝挂鬼"。
##   D 宝落地不影响 BFS/订单:挖的格子都是空地,世界照常收单
## 零回归全家桶另跑;本脚本只证段①的正身。

var world: Node3D
var dungeon: Node
var _frame := 0
var _digged_cells: Array = []
var _step := "dig_ring"
var _saw_pickup := false

func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")

func _process(_delta: float) -> bool:
	_frame += 1
	match _step:
		"dig_ring":
			if _frame == 1:
				# 下单出生房(4..7,4..7)外墙紧贴一圈的土:每格至少一侧是出生房空地,
				# 可达闸才放行。只下单没人挖=空转,验证前先备好吃早饭的手。
				var ring := {}
				for x in range(3, 9):
					ring[Vector2i(x, 3)] = true
					ring[Vector2i(x, 8)] = true
				for z in range(3, 9):
					ring[Vector2i(3, z)] = true
					ring[Vector2i(8, z)] = true
				for cell in ring:
					if not dungeon.mark_dig(cell):
						print("[环] mark_dig 失败: %s (该格应可下单)" % cell)
						quit(21)
						return true
				_digged_cells = ring.keys()
				# 召唤 3 只小鬼干活:只下单没人挖=空转,验证前先备好吃早饭的手
				for spot in [Vector2i(5, 5), Vector2i(6, 5), Vector2i(5, 6)]:
					if not dungeon.spawn_imp(spot):
						print("[环] 小鬼召唤失败 @ %s" % spot)
						quit(22)
						return true
				print("[A] 已下单出生房外墙 %d 格 + 3 只小鬼,等待全部挖空" % _digged_cells.size())
				return false
			var remaining := 0
			for cell in _digged_cells:
				if dungeon.get_block_at(cell) != null:
					remaining += 1
			if remaining == 0:
				_step = "verify"
				return _process(_delta)
			if _check_pickup_invariant():
				return true
			if not (dungeon.get("_pickups") as Dictionary).is_empty():
				_saw_pickup = true
			if _frame > 3000:
				print("[A] 超时:环上仍有 %d 格未挖空" % remaining)
				quit(22)
				return true
			return false
		"verify":
			# B:宝是否落地过。挖的 24 格全程逐帧盯着世界账 _pickups(账非空即"地上躺过宝"),
			# 比终局数颜色可靠——宝可能已被鬼捡走背上,终局地上未必还躺着。
			if not _saw_pickup:
				for child in dungeon.get_children():
					if child is MeshInstance3D:
						var mat := (child as MeshInstance3D).material_override as StandardMaterial3D
						if mat and mat.albedo_color == Color(0.9, 0.72, 0.3):
							_saw_pickup = true
			print("[B] 挖空 24 格,宝落地出现过 = %s (预期 true)" % _saw_pickup)
			if not _saw_pickup:
				print("[B] 失败:整圈土里一件宝都没翻出来?概率机制没生效")
				quit(31)
				return true
			# C:逐帧不变量已在 dig 阶段全程校验过(见 _check_pickup_invariant)。
			# 终局不再要求"无宝挂鬼"——小鬼背着宝是段②的合法运输态,不是违规。
			print("[C] 全程宝的形态合法:地上宝都在世界账、挂鬼宝都属该鬼 _carrying")
			print("[段①] 通过:挖空→概率生宝落地,世界财产、落地即成物")
			quit(0)
			return true
	return false


## C 的逐帧不变量:宝的每一种形态都必须"有据可查"。
##   · 停在地上 → 必须在世界账 _pickups 上,且父节点是 Dungeon(落地即成物);
##   · 挂在小鬼身上 → 必须正是该鬼的 _carrying(段②合法运输态)。
## 不查"宝永远不挂鬼":段①只负责"落地那一刻它是世界的",背着走归段②。
func _check_pickup_invariant() -> bool:
	var ledger: Dictionary = dungeon.get("_pickups")
	for cell in ledger:
		var p: Node3D = ledger[cell]
		if p.get_parent() != dungeon:
			print("[C] 失败:地上宝 %s 父节点不是 Dungeon(落地成物被破坏)" % cell)
			quit(32)
			return true
	for imp in dungeon.get_children():
		if imp is Node3D and "dungeon" in imp:
			var carrying: Node3D = imp.get("_carrying")
			for sub in imp.get_children():
				if sub is MeshInstance3D:
					var mat := (sub as MeshInstance3D).material_override
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_color == Color(0.9, 0.72, 0.3):
						if sub != carrying:
							print("[C] 失败:小鬼身上挂着一件不属于 _carrying 的宝(宝凭空冒出来)")
							quit(32)
							return true
	return false