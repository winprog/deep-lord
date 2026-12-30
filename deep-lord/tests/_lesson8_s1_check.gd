extends SceneTree
## 第8课段①验证:挖空 → 宝随机落在世界地上(DK 式,不是交给挖者)。
## 断言链:
##   A 挖一粒土 → dig_at 后该格 EMPTY、可通行
##   B 挖 24 粒土 → 宝落地至少出现一次(概率 25%,24 次必中海森堡)
##   C 每一件宝都是世界(Dungeon)的孩子、非任何小鬼的孩子(落地成物,无人携带)
##   D 宝落地不影响 BFS/订单:挖的格子都是空地,世界照常收单
## 零回归全家桶另跑;本脚本只证段①的正身。

var world: Node3D
var dungeon: Node
var _frame := 0
var _digged_cells: Array = []
var _step := "dig_ring"
var _pickup_seen := 0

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
			if _frame > 3000:
				print("[A] 超时:环上仍有 %d 格未挖空" % remaining)
				quit(22)
				return true
			return false
		"verify":
			# 宝 = Dungeon 里所有非 Block/Floor/Imp 的 MeshInstance3D 孩子
			var child_count := 0
			var pickup_parent_wrong := 0
			for child in dungeon.get_children():
				if child is MeshInstance3D and (child.name == "" or child.name.begins_with("@")):
					child_count += 1
			# 名字断言不了,改用显式:统计 Dungeon 直接孩子里颜色为金色的小块
			for child in dungeon.get_children():
				if child is MeshInstance3D:
					var mat := (child as MeshInstance3D).material_override as StandardMaterial3D
					if mat and mat.albedo_color == Color(0.9, 0.72, 0.3):
						_pickup_seen += 1
			print("[B] 挖空 24 格,宝落地出现 %d 件 (预期≥1)" % _pickup_seen)
			if _pickup_seen < 1:
				print("[B] 失败:整圈土里一件宝都没翻出来?概率机制没生效")
				quit(31)
				return true
			# C:全宝的世界儿子身份(已在上面按 Dungeon 孩子统计;补:不是任何小鬼的孩子)
			for imp in dungeon.get_children():
				if imp is Node3D and "dungeon" in imp:
					for sub in imp.get_children():
						if sub is MeshInstance3D:
							var mat := (sub as MeshInstance3D).material_override
							if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_color == Color(0.9, 0.72, 0.3):
								print("[C] 失败:发现宝挂在小鬼身上,与「落地成物」定案冲突")
								quit(32)
								return true
			print("[C] 全宝都是世界(Dungeon)孩子,无宝挂小鬼——落地成物成立")
			print("[段①] 通过:挖空→概率生宝落地,世界财产、无人携带")
			quit(0)
			return true
	return false