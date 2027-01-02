class_name Fort
extends Outpost
## Аванпост на общей карте. Здание, вещи, крыша и знамёна те же, что на отдельной карте аванпоста, а где край и как дойти,
## знает общая карта: препятствия она забирает себе через lend(). Все числа Outpost отсчитываются от начала этого узла.

const ID := "outpost"
## Стены, которые на отдельной карте замыкали лагерь у костра: тут вокруг луг.
const OPEN := ["Wall7", "Wall16", "Wall19", "FloorCol"]
## Сначала маг за столом, потом двое во дворе и двое у мага.
const SPOTS: Array[Vector2] = [Wilds.FORT + Vector2(0, -21.75), Wilds.FORT + Vector2(-4.4, 4.6), Wilds.FORT + Vector2(4.6, 3.6), Wilds.FORT + Vector2(-2.7, -17.4), Wilds.FORT + Vector2(2.7, -17.4)]
const KINDS: Array[String] = ["mage", "sword", "sword", "sword", "sword"]
const LAND := Rect2(Wilds.FORT + Vector2(-11, -25.5), Vector2(22, 41))   ## выманил дальше: вернутся на места

var world: OpenWorld
var _rows := {}                       ## коллайдер вещи -> её строка в препятствиях карты
var _clock := 0.0

static func make(w: OpenWorld) -> Fort:
	var f := Fort.new()
	f.world = w
	f.name = "Fort"
	f.position = BuiltArena.v3(Wilds.FORT)
	var m := (load("res://assets/models/outpost.glb") as PackedScene).instantiate()
	m.name = "Model"
	f.add_child(m)
	return f

# это часть карты, а не карта
func _enter_tree() -> void: pass
func _exit_tree() -> void: pass

func _ready() -> void:
	_clear_outside()
	super()
	posted = false
	sounded.connect(func(at: Vector3, loud: float) -> void: world.sounded.emit(at, loud))

## Убирает то, что на отдельной карте лежало за стенами: землю, скалы, валуны.
func _clear_outside() -> void:
	for n in find_children("*", "StaticBody3D", true, false): if OPEN.has(str(n.name).get_slice("-", 0)): n.free()
	(find_child("Ground", true, false) as Node).free()
	if DisplayServer.get_name() == "headless": return
	var r := find_child("Rubble", true, false) as MeshInstance3D
	var out := ArrayMesh.new()
	for s in r.mesh.get_surface_count():
		var arr := r.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			var mid := (v[idx[i]] + v[idx[i + 1]] + v[idx[i + 2]]) / 3.0
			if absf(mid.x) < 11.2 and mid.z > -25.4 and mid.z < 15.0 and mid.y > -0.15: keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
		if keep.is_empty(): continue
		arr[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	r.mesh = out

## Сетку считает карта, здесь только собираем, что мешает пройти.
func _survey() -> void:
	for c in find_children("*", "CollisionShape3D", true, false):
		var s := c as CollisionShape3D
		var foot := _footprint(s)
		if foot.size() < 4: continue
		foot.remove_at(foot.size() - 1)                                  # первая точка повторяется в конце
		_rows[s] = ["форма", foot]
		world.solids.append(_rows[s])
	world.covers.append_array(covers)


const NOWHERE: Array = ["круг", Vector2(-9999, -9999), 0.0]
var _broken := {}                     ## строка -> какой была
func opened(s: CollisionShape3D) -> void:
	if not _rows.has(s) or _broken.has(s): return
	_broken[s] = (_rows[s] as Array).duplicate()
	(_rows[s] as Array).assign(NOWHERE)                                 # строку не удаляем: на порядок строк опирается деревня
	world.survey_box(_bounds(_broken[s][1]).grow(3.0))

func restart() -> void:
	things.mend()
	for s: CollisionShape3D in _broken:
		(_rows[s] as Array).assign(_broken[s])
		world.survey_box(_bounds(_broken[s][1]).grow(3.0))
	_broken.clear()

func mine(p: Vector3) -> Vector3: return p - position
func hidden(p: Vector3) -> bool: return super(mine(p))
func at_lair(p: Vector3) -> bool: return roofed(mine(p))
func holds(p: Vector2) -> bool: return Wilds.FORT_BOX.has_point(p)
func watch(p: Vector3) -> Vector3: return super(mine(p)) + position
