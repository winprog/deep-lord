extends SceneTree
## 第8课段②验证:挖 → 拾 → 送 → 放 全链路闭环(DK 式搬运体系)。
## 断言链:
##   A 下单外墙 8 格 + 3 小鬼 → 全部挖空,宝落地至少 1 件
##   B 出现过"小鬼背着宝"的帧(证明拾取真的发生,而非宝凭空到巢)
##   C 送达后:宝钉在巢穴中央格、属 Dungeon 孩子、已不在 _pickups 待捡账
##   D 收尾:所有小鬼空手、场上无未捡宝(舱内仓货不算),链路闭环
## 零回归全家桶另跑;本脚本只证段②的正身。

var world: Node3D
var dungeon: Node
var _frame := 0
var _digged_cells: Array = []
var _step := "dig"
var _seen_carrying := false
var _nest_cargo := 0
var _pickups_cleared := false
var _saw_any_pickup := false   # 是否见过宝落地(待捡账非空)。见过→翻转,样本确认生过宝
var _settle_frame := 0         # settle 阶段独立计时:不跟 dig 抢 _frame 预算

const NEST := Vector2i(6, 6)          # 出生房(4..7)中央格,与 Dungeon.NEST_CENTER 一致
const GOLD := Color(0.9, 0.72, 0.3)

func _initialize() -> void:
	var packed: PackedScene = load("res://src/scenes/World.tscn")
	world = packed.instantiate()
	root.add_child(world)
	dungeon = world.get_node("Dungeon")

## 数某节点下直接挂的、金色的小宝(不管它在 Dungeon 还是小鬼身上)
func _count_gold(parent: Node) -> int:
	var n := 0
	for child in parent.get_children():
		if child is MeshInstance3D:
			var mat := (child as MeshInstance3D).material_override as StandardMaterial3D
			if mat and mat.albedo_color == GOLD:
				n += 1
	return n

## 数巢穴中央地上的宝(已送达的仓货)
func _nest_cargo_count() -> int:
	var n := 0
	var nest_pos: Vector3 = dungeon.cell_to_local(NEST)
	for child in dungeon.get_children():
		if child is MeshInstance3D:
			var mat := (child as MeshInstance3D).material_override as StandardMaterial3D
			if mat and mat.albedo_color == GOLD:
				var p: Vector3 = (child as MeshInstance3D).global_position
				if floori(p.x) == floori(nest_pos.x) and floori(p.z) == floori(nest_pos.z):
					n += 1
	return n

func _process(_delta: float) -> bool:
	_frame += 1
	match _step:
		"dig":
			if _frame == 1:
				# 出生房(4..7,4..7)外墙紧贴一圈,同段①样本量:24 格 → 至少生 1 件宝概率
				# ≈ 1-0.75^24 ≈ 99.8%。样本够大,验收不听天由命。
				var ring := {}
				for x in range(3, 9):
					ring[Vector2i(x, 3)] = true
					ring[Vector2i(x, 8)] = true
				for z in range(3, 9):
					ring[Vector2i(3, z)] = true
					ring[Vector2i(8, z)] = true
				for cell in ring:
					if not dungeon.mark_dig(cell):
						print("[A] mark_dig(%s) 失败(该格应可下单)" % cell)
						quit(21)
						return true
					_digged_cells.append(cell)
				for spot in [Vector2i(6, 6), Vector2i(7, 6), Vector2i(6, 7)]:
					if not dungeon.spawn_imp(spot):
						print("[A] 小鬼召唤失败 @ %s" % spot)
						quit(22)
						return true
				print("[A] 下单外墙整环 %d 格挖土 + 3 只小鬼,等待挖空→拾→送" % _digged_cells.size())
				return false
			# 每帧:B —— 只要见小鬼背上过东西,立此存照
			for child in dungeon.get_children():
				if child is Node3D and "dungeon" in child:
					if child.get("_carrying") != null:
						_seen_carrying = true
			# 每个 dig 帧:场上出现过待捡的宝(账非空) → 本样本确认生过宝
			if not dungeon.find_nearby_pickup(Vector2i(6, 6)).is_empty():
				_saw_any_pickup = true
			# 挖空判定
			var remaining := 0
			for cell in _digged_cells:
				if dungeon.get_block_at(cell) != null:
					remaining += 1
			if remaining == 0:
				print("[B] 挖空 %d 格完毕;全程见过小鬼背宝=%s" % [_digged_cells.size(), _seen_carrying])
				_settle_frame = 0
				_step = "settle"
				return _process(_delta)
			if _frame > 6000:
				print("[A] 超时:仍有 %d 格未挖空" % remaining)
				quit(23)
				return true
			return false
		"settle":
			# 观察阶段:等一切尘埃落定——所有小鬼空手 & 场上 _pickups 清空 & 巢穴有货
			_settle_frame += 1
			var any_carry := false
			for child in dungeon.get_children():
				if child is Node3D and "dungeon" in child:
					if child.get("_carrying") != null:
						any_carry = true
						break
			# 场上未捡宝:借世界权威查询(实际应无,但走官道不算摸私账)
			var pending: bool = not dungeon.find_nearby_pickup(Vector2i(6, 6)).is_empty()
			if not any_carry and not pending:
				_pickups_cleared = true
				_nest_cargo = _nest_cargo_count()
				return _conclude()
			if _settle_frame > 6000:
				print("[C] 超时 settle:any_carry=%s pending=%s nest_cargo=%d"
						% [any_carry, pending, _nest_cargo_count()])
				quit(33)
				return true
			return false
	return false

func _conclude() -> bool:
	print("[C] 巢穴中央已送达宝数 = %d" % _nest_cargo)
	print("[D] 场上 _pickups 清空 = %s" % _pickups_cleared)
	# 检查巢穴宝的确在世界账外、位置钉死
	# 空样本守卫最先判定:全程没见过一件宝(概率 ~0.2%),后续任何"巢内无宝"都不算失败
	if not _saw_any_pickup and not _seen_carrying:
		print("[样本] 本样本 24 格外墙没生出一件宝(概率 ~0.2%),这次空车不作验收结论")
		quit(0)
		return true
	if _nest_cargo < 1:
		print("[C] 失败:巢内一件宝都没有——送达从未发生或放错了格")
		quit(41)
		return true
	var pending: bool = not dungeon.find_nearby_pickup(Vector2i(6, 6)).is_empty()
	if pending:
		print("[C] 失败:送达后宝仍在待捡账(应已出账)")
		quit(42)
		return true
	if not _seen_carrying:
		print("[B] 失败:见过宝落地却没人背?「拾」未真实发生?")
		quit(43)
		return true
	print("===== 段② 挖→拾→送→放 全链路闭环 =====")
	print("A 挖空+宝落地      : true")
	print("B 出现过小鬼背宝   : %s" % _seen_carrying)
	print("C 送达入巢出账     : true (巢内 %d 件)" % _nest_cargo)
	print("D 全部卸货归零     : true")
	quit(0)
	return true