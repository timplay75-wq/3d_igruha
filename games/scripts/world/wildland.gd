class_name Wildland
extends "res://scripts/arena/maps/village.gd"
## Дикая местность: землю и скалы рисует Land, остальное ставит карта. От неё идут общая карта (maps/world.gd) и лагеря гоблинов (GoblinCamp).
## Здесь то, о чём Land спрашивает карту, и вещи гоблинов.

var art: Land
var river := PackedVector2Array()
var paved := Rect2()                  ## здесь землю кладёт Land
var middle := 0.0                     ## z, севернее которого склон идёт вверх, а южнее вниз
var shade := Color.WHITE              ## оттенок травы
var isles: Array[PackedVector2Array] = []   ## скалы посреди пещеры, вокруг которых ходят

## 0 под землёй, 1 под открытым небом.
func day_at(_p: Vector2) -> float: return 1.0
## 1: вокруг ровно, 0: склон горы.
func away_at(_x: float) -> float: return 1.0
## Проступают ли здесь из травы скалы.
func crags_at(_p: Vector2) -> bool: return false
## Насколько скалу видно снаружи.
func mouth_at(_x: float, _to: float) -> float: return 0.0
## Сколько метров до ручья и до середины тропы.
func wet_at(_p: Vector2) -> float: return INF
func path_at(_p: Vector2) -> float: return INF
func fits_ground(_p: Vector2) -> bool: return true
func outline_at(_x: float) -> PackedVector2Array: return outline
## Сколько метров до места, где ходят, внутри минус.
func out_of(p: Vector2) -> float:
	var o := _to_poly(p, outline_at(p.x))
	for q in isles: o = maxf(o, -_to_poly(p, q))
	return o

# ------------------------------------------------------------ вещи гоблинов
## Костёр: камни кругом, поленья шалашиком.
func _bonfire(at: Vector2) -> void:
	for i in 11: kit.rock(v3(at + Vector2.from_angle(TAU * i / 11.0) * 0.62, 0.05), kit.r(0.12, 0.18), MapKit.tint("4a4a4e"))
	for i in 5:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		_log(v3(at) + d * 0.42, v3(at) - d * 0.06 + Vector3.UP * 0.5, 0.06, "3a2a1e", 6)
	kit.fire(v3(at, 0.28))

## Бревно, на котором сидят.
func _seat(at: Vector2, turn: float) -> void:
	var way := Vector2.from_angle(deg_to_rad(turn)) * 0.7
	_log(v3(at - way, 0.17), v3(at + way, 0.17), 0.19, "4b3829", 8)

## Вертел над огнём.
func _spit(at: Vector2) -> void:
	for s: float in [-1.0, 1.0]: _log(v3(at + Vector2(s * 0.85, 0)), v3(at + Vector2(s * 0.85, 0), 1.05), 0.04, DARK, 5)
	_log(v3(at + Vector2(-1.0, 0), 1.02), v3(at + Vector2(1.0, 0), 1.02), 0.03, DARK, 5)
	kit.rock(v3(at, 1.02), 0.17, MapKit.tint("6b3b26"), 0.8)

## Шатёр из шкур на двух кольях.
func _tent(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.3, 2.5), turn)
	if not kit.on: return
	var o := _spot(at, turn)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.15, 1.2]: _log(o * Vector3(s * 1.2, 0, z), o * Vector3(-s * 0.16, 2.0, z), 0.05, DARK, 5)
		for k in 5:
			var z := -1.05 + 0.52 * k
			_board(o, Vector3(s * 0.56, 0.93, z), Vector3(0.05, 2.12, 0.55), ["7a5d3f", "6b5036", "856849"][k % 3], Basis(Vector3.BACK, s * 0.545) * Basis(Vector3.UP, kit.r(-0.05, 0.05)))
	_log(o * Vector3(0, 1.84, -1.35), o * Vector3(0, 1.84, 1.45), 0.05, DARK, 5)
	kit._tri(kit._at(o.origin), o * Vector3(-1.0, 0, -1.1), o * Vector3(1.0, 0, -1.1), o * Vector3(0, 1.8, -1.1), o.basis * Vector3.FORWARD, MapKit.tint("3d2e20"))
	kit._tri(kit._at(o.origin), o * Vector3(-1.02, 0.02, 0.9), o * Vector3(1.02, 0.02, 0.9), o * Vector3(0, 1.8, 0.9), o.basis * Vector3.BACK, MapKit.tint("140f0b"))
	_board(o, Vector3(0.62, 0.8, 1.22), Vector3(0.7, 1.5, 0.04), "7a5d3f", Basis(Vector3.BACK, 0.50) * Basis(Vector3.UP, -0.5))
	kit.stone(o * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0, 0.03, 1.9)), Vector3(1.3, 0.06, 0.9), MapKit.tint("5b4632"))

func _bones(at: Vector2) -> void:
	for i in 5:
		var p := at + Vector2(kit.r(-0.45, 0.45), kit.r(-0.35, 0.35))
		var d := Vector2.from_angle(kit.r(0, TAU)) * kit.r(0.13, 0.24)
		_log(v3(p - d, 0.04), v3(p + d, 0.05), 0.028, "c9c2ab", 5)
		for s: float in [-1.0, 1.0]: kit.rock(v3(p + d * s, 0.05), 0.05, MapKit.tint("d3ccb6"))

func _skull(at: Vector2, turn: float, y := 0.0, k := 1.0) -> void:
	var o := Transform3D(_spot(at, turn).basis.scaled(Vector3.ONE * k), v3(at, y))
	kit.rock(o * Vector3(0, 0.14, 0), 0.15, MapKit.tint("d3ccb6"), 0.95)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0.11)), Vector3(0.15, 0.1, 0.12), MapKit.tint("c4bda6"), 0.02)
	for s: float in [-1.0, 1.0]: kit.rock(o * Vector3(s * 0.055, 0.155, 0.125), 0.036, MapKit.tint("17130f"))
