class_name Maps
## Все карты, где можно драться. Новая арена: файл maps/ID.gd (наследник BuiltArena) и строка здесь, в меню она появится сама.

## title и note видны в меню, там же картинка assets/maps/<id>.jpg. foes: с кем там бой, пока не выбрали других;
## не указаны, значит такие же, как на арене.
const LIST := {
	arena = {title = "Арена", note = "Круг и шесть колонн, ловушек нет"},
	outpost = {title = "Аванпост", note = "Костёр у ворот, двор, коридор и зал мага. Стража сначала тебя не видит",
		foes = [{kind = "mage", level = 2}, {kind = "sword"}, {kind = "sword"}, {kind = "sword"}, {kind = "sword"}]},
	divide = {title = "Перегородка", note = "Небольшой двор, стена посередине"},
	plaza = {title = "Площадь", note = "Самая большая и открытая, для толпы"},
	ring = {title = "Круг над бездной", note = "Маленькая, спрятаться негде"},
	rift = {title = "Расщелина", note = "Через пропасть только два моста, а снаряды летят"},
	forge = {title = "Кузница", note = "Русла лавы и огненные гейзеры"},
	crypt = {title = "Склеп", note = "Тесные ходы, зал посередине, шипы"},
	mill = {title = "Жернова", note = "Пилы и шипы вокруг источника маны"},
	garden = {title = "Заброшенный сад", note = "Низкие ограды и источники маны"},
	sands = {title = "Раскоп", note = "Песок, ямы и валуны"},
}

## Мирная деревня. Боя в ней нет, поэтому среди карт её не показываем, туда ведёт своя кнопка.
const VILLAGE := "village"
## Общая карта обычной игры. В мастерской её пока нет.
const WORLD := "world"

static func title_of(id: String) -> String: return LIST[id].title if has(id) else "Деревня" if id == VILLAGE else "" if id == WORLD else id
static func has(id: String) -> bool: return LIST.has(id)

## Собирает карту: осталось добавить её в сцену. У арены и аванпоста есть нарисованная модель, остальные строит их скрипт.
static func build(id: String) -> Place:
	var file := "res://scripts/arena/maps/%s.gd" % id
	if not ResourceLoader.exists(file): file = "res://scripts/arena/%s.gd" % id
	var p := (load(file) as GDScript).new() as Place
	p.id = id
	p.title = title_of(id)
	p.name = "Place"
	var model := "res://assets/models/%s.glb" % id
	if ResourceLoader.exists(model):
		var m := (load(model) as PackedScene).instantiate()
		m.name = "Model"
		p.add_child(m)
	return p
