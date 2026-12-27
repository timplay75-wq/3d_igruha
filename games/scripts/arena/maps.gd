class_name Maps
## Все места, где можно драться. Новая арена: файл в maps/ и строка здесь.

const ID := 0
const TITLE := 1
const NOTE := 2
const FILE := 3

const LIST: Array[Array] = [
	["court", "Двор", "Первая арена: круг и шесть колонн", ""],
	["divide", "Перегородка", "Небольшой двор, стена посередине", "res://scripts/arena/maps/divide.gd"],
]

static func find(id: String) -> int:
	for i in LIST.size(): if LIST[i][ID] == id: return i
	return 0

static func build(id: String) -> Arena:
	var row: Array = LIST[find(id)] if not id.begins_with("_") else [id, "", "", "res://scripts/arena/maps/%s.gd" % id]
	var a: Arena
	if row[FILE] == "":
		a = Arena.new()
		a.add_child((load("res://assets/models/arena.glb") as PackedScene).instantiate())
	else: a = (load(row[FILE]) as GDScript).new()
	a.name = "Arena"
	return a
