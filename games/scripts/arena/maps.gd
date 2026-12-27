class_name Maps
## Все места, где можно драться. Новая арена: файл в maps/ и строка здесь.

const ID := 0
const TITLE := 1
const NOTE := 2
const FILE := 3

const LIST: Array[Array] = [
	["court", "Двор", "Круг и шесть колонн, ловушек нет", ""],
	["divide", "Перегородка", "Небольшой двор, стена посередине", "res://scripts/arena/maps/divide.gd"],
	["plaza", "Площадь", "Самая большая и открытая, для толпы", "res://scripts/arena/maps/plaza.gd"],
	["ring", "Круг над бездной", "Маленькая, спрятаться негде", "res://scripts/arena/maps/ring.gd"],
	["rift", "Расщелина", "Через пропасть только два моста, а снаряды летят", "res://scripts/arena/maps/rift.gd"],
	["forge", "Кузница", "Русла лавы и огненные гейзеры", "res://scripts/arena/maps/forge.gd"],
	["crypt", "Склеп", "Тесные ходы, зал посередине, шипы", "res://scripts/arena/maps/crypt.gd"],
	["mill", "Жернова", "Пилы и шипы вокруг источника маны", "res://scripts/arena/maps/mill.gd"],
	["garden", "Заброшенный сад", "Низкие ограды и источники маны", "res://scripts/arena/maps/garden.gd"],
	["sands", "Раскоп", "Песок, ямы и валуны", "res://scripts/arena/maps/sands.gd"],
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
