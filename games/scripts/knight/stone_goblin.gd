class_name StoneGoblin
extends Archer
## Гоблин с камнями: вместо лучника. Достаёт камень из мешка на боку и кидает. Камень сбивает каст, щит его держит.
## Такой же мелкий и слабый, как гоблин с дубинкой. Когда убегать, решает StoneGoblinBrain.

var seated := 0.0                     ## 1 сидит у костра, 0 стоит

func sort() -> String: return "goblin_stone"

func _measure() -> void:
	super()
	hp_max = Balance.STONE_HP
	swift = Balance.KNIGHT_SWIFT * Balance.STONE_SWIFT
	heft = Balance.GOBLIN_HEFT
	hop_every = Balance.STONE_HOP_EVERY
	hop_far = Balance.GOBLIN_HOP_FAR
	hop_time = Balance.GOBLIN_HOP_TIME
	wits = 0.35

func tall() -> float: return Balance.GOBLIN_TALL
func hit_radius() -> float: return Balance.GOBLIN_RADIUS
func hard_blow() -> Act: return Act.STONE
func can_hop() -> bool: return Balance.GOBLIN_HOP_EVERY < 100.0 and hop_in <= 0.0 and bound_left <= 0.0 and act == Act.NONE

## Куда метил, на столько и бросил: чуть дальше камень уже упадёт.
func aims_at() -> float: return clampf(Place.flat(intent.aim - global_position).length(), 2.0, Balance.ARROW_RANGE / Balance.STONE_DROPS)

func _loose() -> void:
	var p := Arrow.loose(self, _blow)
	p.life = aims_at() * Balance.STONE_DROPS / Arrow.speed_of(_blow)
	loosed.emit(p)
