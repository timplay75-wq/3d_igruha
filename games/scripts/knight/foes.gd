class_name Foes
## Враги без магии: кого можно позвать в бой. Все они Knight, поэтому отряд и бой обращаются с ними одинаково.
## words: один, два, пять таких врагов.

const LIST := {
	sword = {title = "Рыцарь", words = ["рыцарь", "рыцаря", "рыцарей"], note = "Меч и три удара. Бьют по двое, остальные заходят с боков", scene = "res://scenes/knight.tscn"},
	shield = {title = "Рыцарь со щитом", words = ["щитоносец", "щитоносца", "щитоносцев"], note = "Спереди закрыт, магия проходит слабо. Обойди сбоку или отбрось щит", scene = "res://scenes/knight_shield.tscn"},
	heavy = {title = "Сильный рыцарь", words = ["сильный рыцарь", "сильных рыцаря", "сильных рыцарей"], note = "Больше и медленнее, слабые попадания его не сбивают", scene = "res://scenes/knight_heavy.tscn"},
	archer = {title = "Лучник", words = ["лучник", "лучника", "лучников"], note = "Держится далеко и целится, пока видна линия выстрела. Вплотную отбегает", scene = "res://scenes/archer.tscn"},
}

## На что смотреть, когда он выходит.
const HINTS := {
	sword = "Блеснул меч: уходи вбок",
	shield = "Щитоносца обходи сбоку",
	heavy = "Сильного рыцаря слабый удар не собьёт",
	archer = "Видна линия выстрела: уходи с неё",
}

## Готовый враг с мозгом: осталось добавить в сцену и сказать мозгу, где камни (covers) и край экрана (view).
static func make(id: String) -> Knight:
	var k := (load(LIST[id].scene) as PackedScene).instantiate() as Knight
	k.set_brain(ArcherBrain.new() if id == "archer" else KnightBrain.new())
	return k
