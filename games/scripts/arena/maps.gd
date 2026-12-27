class_name Maps
## Карты, на которых идёт бой. Новая строка здесь, и карта сама появляется в меню.

## id: название, подсказка, скрипт карты (наследник Place). Модель берётся из assets/models/<id>.glb, если она есть,
## картинка для меню из assets/maps/<id>.jpg. foes: с кем там бой, пока не выбрали других; не указаны, значит такие же, как на арене.
const LIST := {
	arena = {title = "Арена", note = "Круглый двор с колоннами, всё на виду", file = "res://scripts/arena/arena.gd"},
	outpost = {title = "Аванпост", note = "Ворота, двор, коридор и зал мага. Стража сначала тебя не видит", file = "res://scripts/arena/outpost.gd",
		foes = [{kind = "mage", level = 2}, {kind = "sword"}, {kind = "sword"}, {kind = "sword"}, {kind = "sword"}]},
}

static func has(id: String) -> bool: return LIST.has(id)

## Собирает карту: осталось добавить её в сцену.
static func build(id: String) -> Place:
	var about: Dictionary = LIST[id]
	var p := (load(about.file) as GDScript).new() as Place
	p.id = id
	p.title = about.title
	p.name = "Arena"
	var model := "res://assets/models/%s.glb" % id
	if ResourceLoader.exists(model):
		var m := (load(model) as PackedScene).instantiate()
		m.name = "Model"
		p.add_child(m)
	return p
