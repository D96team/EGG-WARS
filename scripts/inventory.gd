extends RefCounted

var bag: Array = []
var stack_limits: Dictionary


func _init(limits: Dictionary) -> void:
	stack_limits = limits


func reset(slots: int) -> void:
	bag.clear()
	for i in slots:
		bag.append({"id": "", "n": 0})
	bag[0] = {"id": "pistol", "n": 1}
	bag[1] = {"id": "knife", "n": 1}


func item_id(i: int) -> String:
	if i < 0 or i >= bag.size():
		return ""
	return String(bag[i]["id"])


func quantity(i: int) -> int:
	if i < 0 or i >= bag.size():
		return 0
	return int(bag[i]["n"])


func set_slot(i: int, id: String, n: int) -> void:
	if i < 0 or i >= bag.size():
		return
	bag[i] = {"id": id, "n": n}


func count_item(id: String) -> int:
	var t := 0
	for i in bag.size():
		if item_id(i) == id:
			t += quantity(i)
	return t


## 第一个装着 id 的格子（-1 = 没有）
func find_item(id: String) -> int:
	for i in bag.size():
		if item_id(i) == id and quantity(i) > 0:
			return i
	return -1


func stack_limit(id: String) -> int:
	return int(stack_limits.get(id, 1))


func first_empty() -> int:
	for i in bag.size():
		if item_id(i) == "":
			return i
	return -1


## 第一个空格，但跳过「手上这一格」——商店发货 / 站点兑换用：
## 刚把手里的蛋交出去，那一格空了，新东西不该立刻顶到手上（玩家会觉得「蛋被替换了」）
func first_empty_except(except_slot: int) -> int:
	for i in bag.size():
		if i != except_slot and item_id(i) == "":
			return i
	return -1


## 还能再塞下几个这种东西（叠满的格子不算）
func room(id: String) -> int:
	var cap := stack_limit(id)
	var room := 0
	for i in bag.size():
		if item_id(i) == id:
			room += maxi(0, cap - quantity(i))
		elif item_id(i) == "":
			room += cap
	return room


## 塞东西：先叠同种，再从当前格 / 第一个空格找地方。
## 返回最后一个落点格子（一个都塞不下返回 -1）。
## 关键：n 比一格容量大时会继续往下一格放 —— 旧版只填「剩余容量」就 return，多出来的直接吃掉。
## use_slot = false 时绝不占用手上那一格（商店买货 / 站点兑换用）。
func add_item(id: String, n: int, slot: int, use_slot: bool = true) -> int:
	var cap := stack_limit(id)
	var left := n
	var last := -1
	if cap > 1:
		for i in bag.size():
			if left <= 0:
				break
			if item_id(i) == id and quantity(i) < cap:
				var put: int = mini(left, cap - quantity(i))
				set_slot(i, id, quantity(i) + put)
				left -= put
				last = i
	while left > 0:
		var at := -1
		if use_slot and item_id(slot) == "":
			at = slot
		elif not use_slot:
			at = first_empty_except(slot)
			if at < 0:
				at = first_empty()        # 真的只剩手上这格了才退回原逻辑
		else:
			at = first_empty()
		if at < 0:
			break
		var put2: int = mini(left, cap)
		set_slot(at, id, put2)
		left -= put2
		last = at
	return last


func take_item(i: int, n: int = 1) -> void:
	var cur := quantity(i)
	if cur - n <= 0:
		set_slot(i, "", 0)
	else:
		set_slot(i, item_id(i), cur - n)
