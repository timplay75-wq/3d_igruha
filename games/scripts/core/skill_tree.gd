class_name SkillTree
## Древо навыков, которое собирают в редакторе: ячейки, цепи между ними, отмена правок, файл.
## На бой не влияет: действует только готовое древо, см. ReadyTree. Картинка и мышь в TreeCanvas, страница в TreePage.

const PATH := "user://tree.json"
const NOTE := "Древо навыков.txt"
const GRID := 40.0                    ## ячейки встают по этой сетке
const STEP := 160.0                   ## на столько отстоит новая ячейка цепи
const UNDO := 200

## Вид ячейки
enum Kind { PASSIVE, SKILL, KNOT, ROOT }
const KINDS: Array[String] = ["Пассивка", "Скилл", "Сходка", "Начало"]
const RADIUS: Array[float] = [30.0, 38.0, 46.0, 104.0]

const SCHOOLS: Array[String] = ["мана", "огонь", "ветер", "лёд", "земля", "кровь", "тень", "общая"]
const COLORS: Array[Color] = [Look.MANA, Look.FIRE, Look.WIND, Color(0.66, 0.86, 1.0), Color(0.80, 0.63, 0.40), Color(0.90, 0.25, 0.32), Color(0.62, 0.46, 0.92), Color(0.74, 0.78, 0.84)]

## id: {at, name, note, school, kind, icon, cost, all, round}. all: чтобы взять, нужны все ячейки, от которых идут цепи, а не любая из них.
## round: скилл рисуется кругом, а не ромбом
var cells: Dictionary[int, Dictionary] = {}
var links: Array[Vector2i] = []       ## цепь: из какой ячейки в какую
var taken: Dictionary[int, bool] = {} ## что взято в пробе

var _next := 1
var _past: Array[Dictionary] = []
var _future: Array[Dictionary] = []
var _last := ""                       ## чем была прошлая правка: одинаковые подряд отменяются разом

# ================================================================ правки
## Запомнить, как было. Зовут перед каждой правкой. same: подряд идущие правки с этим именем считаются одной.
func remember(same := "") -> void:
	if same != "" and same == _last: return
	_last = same
	_past.append(_copy())
	if _past.size() > UNDO: _past.pop_front()
	_future.clear()

func can_undo() -> bool: return not _past.is_empty()
func can_redo() -> bool: return not _future.is_empty()
func undo() -> void: _swap(_past, _future)
func redo() -> void: _swap(_future, _past)

func _swap(from: Array[Dictionary], to: Array[Dictionary]) -> void:
	if from.is_empty(): return
	to.append(_copy())
	var s: Dictionary = from.pop_back()
	cells = s.cells
	links = s.links
	_last = ""
	_settle()

func _copy() -> Dictionary: return {cells = cells.duplicate(true), links = links.duplicate()}

func add(at: Vector2, like: Dictionary = {}) -> int:
	var id := _next
	_next += 1
	var c := {name = "", note = "", school = 0, kind = Kind.PASSIVE, icon = "", cost = 1, all = false, round = false}
	for k: String in like: c[k] = like[k]
	c.at = at.snapped(Vector2.ONE * GRID)
	cells[id] = c
	return id

func remove(ids: Array[int]) -> void:
	for id in ids: cells.erase(id)
	links = links.filter(func(l: Vector2i) -> bool: return cells.has(l.x) and cells.has(l.y))
	_settle()

## Протянуть цепь. Если она уже есть в обратную сторону, разворачивается. Ответ: изменилось ли что-нибудь.
func link(a: int, b: int) -> bool:
	if not may_link(a, b): return false
	links.erase(Vector2i(b, a))
	links.append(Vector2i(a, b))
	_settle()
	return true

func may_link(a: int, b: int) -> bool: return a != b and cells.has(a) and cells.has(b) and not links.has(Vector2i(a, b))

func unlink(l: Vector2i) -> void:
	links.erase(l)
	_settle()

## Вставить ячейку посередине цепи.
func split(l: Vector2i) -> int:
	var id := add((cells[l.x].at + cells[l.y].at) * 0.5, {school = cells[l.y].school})
	links.erase(l)
	links.append(Vector2i(l.x, id))
	links.append(Vector2i(id, l.y))
	_settle()
	return id

## Копия нескольких ячеек вместе с цепями между ними.
func twin(ids: Array[int], shift: Vector2) -> Array[int]:
	var pair := {}
	for id in ids: pair[id] = add(cells[id].at + shift, cells[id])
	for l: Vector2i in links.duplicate():
		if pair.has(l.x) and pair.has(l.y): links.append(Vector2i(pair[l.x], pair[l.y]))
	var out: Array[int] = []
	out.assign(pair.values())
	return out

## Приставить чужое дерево справа от своего. Ответ: новые ячейки.
func graft(from: SkillTree) -> Array[int]:
	var shift := Vector2.ZERO
	if not cells.is_empty():
		var right := -INF
		var left := INF
		for id in cells: right = maxf(right, cells[id].at.x)
		for id in from.cells: left = minf(left, from.cells[id].at.x)
		shift.x = right - left + STEP * 2.0
	var pair := {}
	for id in from.cells: pair[id] = add(from.cells[id].at + shift, from.cells[id])
	for l in from.links: links.append(Vector2i(pair[l.x], pair[l.y]))
	var out: Array[int] = []
	out.assign(pair.values())
	return out

## Свободное место рядом с точкой: сначала сама точка, потом всё дальше вбок от направления dir.
func free_spot(at: Vector2, dir := Vector2.RIGHT) -> Vector2:
	var side := Vector2(-dir.y, dir.x)
	for i in 40:
		var p := at + side * ceilf(i * 0.5) * 120.0 * (1.0 if i % 2 == 1 else -1.0)
		if _is_free(p): return p
	return at

func _is_free(p: Vector2) -> bool:
	for id in cells: if p.distance_to(cells[id].at) < 100.0: return false
	return true

# ================================================================ проба
func before(id: int) -> Array[int]:
	var out: Array[int] = []
	for l in links: if l.y == id: out.append(l.x)
	return out

## Можно ли взять ячейку, если уже взяты have.
func opens(id: int, have: Dictionary[int, bool]) -> bool:
	var need := before(id)
	if need.is_empty(): return true
	if cells[id].all: return need.all(func(q: int) -> bool: return have.has(q))
	return need.any(func(q: int) -> bool: return have.has(q))

func take(id: int) -> bool:
	if taken.has(id) or not opens(id, taken): return false
	taken[id] = true
	return true

## Отдать ячейку. Всё, что без неё не держится, отдаётся тоже.
func give_back(id: int) -> void:
	taken.erase(id)
	_settle()

func spent() -> int:
	var n := 0
	for id in taken: n += int(cells[id].cost)
	return n

func price() -> int:
	var n := 0
	for id in cells: n += int(cells[id].cost)
	return n

## Оставляет из взятого только то, до чего можно дойти от начала.
func _settle() -> void:
	var ok: Dictionary[int, bool] = {}
	var grew := true
	while grew:
		grew = false
		for id in taken:
			if not ok.has(id) and cells.has(id) and opens(id, ok): ok[id] = true; grew = true
	taken = ok

# ================================================================ файл
func to_json() -> String:
	var all := []
	for id in cells:
		var c: Dictionary = cells[id].duplicate()
		c.id = id
		c.x = c.at.x
		c.y = c.at.y
		c.erase("at")
		c.school = SCHOOLS[c.school]
		all.append(c)
	return JSON.stringify({edition = 1, cells = all, links = links.map(func(l: Vector2i) -> Array: return [l.x, l.y]), taken = taken.keys()})

## Читает дерево, пропуская всё, что не похоже на правду. Ответ: получилось ли.
func from_json(text: String) -> bool:
	var j := JSON.new()
	if j.parse(text) != OK or not j.data is Dictionary or not (j.data as Dictionary).get("cells") is Array: return false
	var d: Dictionary = j.data
	cells.clear(); links.clear(); taken.clear()
	_past.clear(); _future.clear(); _last = ""
	_next = 1
	for q: Variant in d.cells:
		if not q is Dictionary: continue
		var c: Dictionary = q
		var id := int(_num(c, "id", 0))
		if id <= 0 or cells.has(id): continue
		cells[id] = {
			at = Vector2(_num(c, "x", 0), _num(c, "y", 0)), name = str(c.get("name", "")), note = str(c.get("note", "")),
			school = maxi(0, SCHOOLS.find(str(c.get("school", "")))), kind = clampi(int(_num(c, "kind", 0)), 0, KINDS.size() - 1),
			icon = str(c.get("icon", "")), cost = clampi(int(_num(c, "cost", 1)), 0, 9), all = c.get("all") == true, round = c.get("round") == true}
		_next = maxi(_next, id + 1)
	for q: Variant in _list(d, "links"):
		if q is Array and (q as Array).size() == 2 and q.all(_is_num) and may_link(int(q[0]), int(q[1])): links.append(Vector2i(int(q[0]), int(q[1])))
	for q: Variant in _list(d, "taken"): if _is_num(q) and cells.has(int(q)): taken[int(q)] = true
	_settle()
	return true

static func _is_num(v: Variant) -> bool: return v is float or v is int
static func _num(c: Dictionary, key: String, other: float) -> float: return c[key] if _is_num(c.get(key)) else other
static func _list(d: Dictionary, key: String) -> Array: return d[key] if d.get(key) is Array else []

## Пишет в соседний файл и подменяет им прежний: если игра погаснет посреди записи, старое дерево уцелеет.
func save() -> bool:
	var f := FileAccess.open(PATH + ".new", FileAccess.WRITE)
	if f == null: return false
	var whole := f.store_string(to_json())
	f.close()
	if not whole or DirAccess.rename_absolute(PATH + ".new", PATH) != OK: return false
	Settings.note(NOTE, words())
	return true

## Файл не читается: откладываем его в сторону и начинаем с пустого, чтобы не записать поверх.
func load_file() -> void:
	if not FileAccess.file_exists(PATH): return
	if not from_json(FileAccess.get_file_as_string(PATH)): DirAccess.rename_absolute(PATH, PATH + ".broken")

## Всё дерево обычным текстом, для файла рядом с игрой. Последней строкой код, по нему дерево можно собрать заново.
func words() -> String:
	var out := PackedStringArray(["Ячеек: %d, цепей: %d, очков на всё: %d" % [cells.size(), links.size(), price()], ""])
	for s in SCHOOLS.size():
		var mine := cells.keys().filter(func(id: int) -> bool: return cells[id].school == s)
		if mine.is_empty(): continue
		out.append(SCHOOLS[s].to_upper())
		for id: int in mine:
			var c := cells[id]
			var line := "  %s (%s, очков %d)" % [title(id), KINDS[c.kind].to_lower(), c.cost]
			if c.note != "": line += ": " + (c.note as String).replace("\n", " ")
			var from := before(id)
			if not from.is_empty(): line += ". После: " + (" и " if c.all else " или ").join(from.map(title))
			out.append(line)
		out.append("")
	out.append("Код: " + to_json())
	return "\n".join(out)

func title(id: int) -> String: return cells[id].name if cells[id].name != "" else "без названия %d" % id
