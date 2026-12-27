class_name Maps
## Все карты, где можно драться. Новая арена: файл maps/ID.gd (наследник BuiltArena) и строка здесь.

const LIST := {
	"arena": {title = "Двор", note = "Круг и шесть колонн, ловушек нет"},
	"outpost": {title = "Аванпост", note = "Костёр у ворот, двор, коридор и зал мага"},
	"divide": {title = "Перегородка", note = "Небольшой двор, стена посередине"},
	"plaza": {title = "Площадь", note = "Самая большая и открытая, для толпы"},
	"ring": {title = "Круг над бездной", note = "Маленькая, спрятаться негде"},
	"rift": {title = "Расщелина", note = "Через пропасть только два моста, а снаряды летят"},
	"forge": {title = "Кузница", note = "Русла лавы и огненные гейзеры"},
	"crypt": {title = "Склеп", note = "Тесные ходы, зал посередине, шипы"},
	"mill": {title = "Жернова", note = "Пилы и шипы вокруг источника маны"},
	"garden": {title = "Заброшенный сад", note = "Низкие ограды и источники маны"},
	"sands": {title = "Раскоп", note = "Песок, ямы и валуны"},
}

static func build(id: String) -> Place:
	var file := "res://scripts/arena/maps/%s.gd" % id
	var p: Place = (load(file) as GDScript).new() if ResourceLoader.exists(file) else Place.make(id if LIST.has(id) else "arena")
	p.name = "Place"
	return p
