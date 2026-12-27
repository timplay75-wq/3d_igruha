class_name Wardrobe
## ЗАГЛУШКА до моделей: места под вещи и плащ. Настоящий гардероб кладёт ветка с моделями, при слиянии брать её файл.

const PLACES := {head = "Голова", shoulders = "Плечи", body = "Тело", back = "Спина", wrists = "Запястья", right = "Правая рука", left = "Левая рука"}
const THINGS := {cape = {title = "Синий плащ", place = "back", note = "Летит за движением"}}
const PATH := "user://wardrobe.cfg"

static var worn := {back = "cape"}

static func put(id: String) -> void: worn[THINGS[id].place] = id
static func take(place: String) -> void: worn.erase(place)
static func of(place: String) -> Array: return THINGS.keys().filter(func(id: String) -> bool: return THINGS[id].place == place)
