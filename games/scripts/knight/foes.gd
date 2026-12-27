class_name Foes
## Враги без магии: кого можно позвать в бой. Все они Knight, поэтому отряд и бой обращаются с ними одинаково.

const LIST := {
	sword = {title = "Рыцарь", note = "Меч, три удара. Ходят группой и бьют по двое", scene = "res://scenes/knight.tscn"},
	shield = {title = "Рыцарь со щитом", note = "Спереди закрыт щитом, магия проходит слабо. Обойди сбоку или отбрось щит", scene = "res://scenes/knight_shield.tscn"},
	heavy = {title = "Сильный рыцарь", note = "Больше и медленнее, слабые попадания его не сбивают", scene = "res://scenes/knight_heavy.tscn"},
}

## Готовый враг с мозгом: осталось добавить в сцену и сказать мозгу, где камни (covers) и край экрана (view).
static func make(id: String) -> Knight:
	var k := (load(LIST[id].scene) as PackedScene).instantiate() as Knight
	k.set_brain(KnightBrain.new())
	return k
