class_name FirePillar
extends Node3D
## Столб огня: метка на земле, потом взрыв снизу, потом земля ещё немного горит.

signal erupted

var source: Mage
var age := 0.0
var fired := false
var radius := 0.0                      ## в режиме шире или уже обычного
var burn := 0.0                        ## и земля горит столько же или меньше
var _tick := 0.0

static func spawn(src: Mage, at: Vector3) -> FirePillar:
	var p := FirePillar.new()
	p.source = src
	p.position = at
	p.radius = Balance.PILLAR_RADIUS * src.size(Spells.School.FIRE)
	p.burn = Balance.PILLAR_BURN_TIME * src.lasts(Spells.School.FIRE)
	p._put(src.get_parent())
	return p

## Столб сам по себе, ничей: гейзер арены.
static func wild(parent: Node, at: Vector3) -> FirePillar:
	var p := FirePillar.new()
	p.position = at
	p._put(parent)
	return p

func _put(parent: Node) -> void:
	parent.add_child(self)
	add_to_group("pillars")
	reset_physics_interpolation()

func time_to_burst() -> float: return Balance.PILLAR_DELAY - age
## Сколько ещё гореть земле.
func time_left() -> float: return Balance.PILLAR_DELAY + burn - age
func burning() -> bool: return fired and age < Balance.PILLAR_DELAY + burn

func _physics_process(dt: float) -> void:
	age += dt
	if not fired:
		if age >= Balance.PILLAR_DELAY:
			fired = true
			_tick = 0.35
			erupted.emit()
			Combat.heat(self, global_position, global_position, radius, 0.6, source)
			for m in _inside():
				var out := m.global_position - global_position
				var h := Hit.make(Hit.Kind.PILLAR, Balance.PILLAR_DAMAGE, source, m.chest())
				h.push = out.normalized() * 5.0
				h.stagger = 0.35
				h.burns = true
				h.heavy = Balance.PILLAR_BREAKS_SHIELD
				m.take_hit(h)
		return
	if not burning():
		remove_from_group("pillars")
		if age > Balance.PILLAR_DELAY + burn + 1.5: queue_free()
		return
	_tick -= dt
	if _tick <= 0.0:
		_tick += 0.25
		Combat.heat(self, global_position, global_position, radius, 0.06, source)
		for m in _inside():
			var h := Hit.make(Hit.Kind.FLAME, Balance.PILLAR_BURN_DPS * 0.25, source, m.chest())
			h.breaks_cast = false
			h.burns = true
			h.ground = true
			m.take_hit(h)

## Порыв раздул огонь волной: земля догорит раньше.
func fan() -> void: age += Balance.FAN_EATS
## Холод гасит землю: k = 1 отнимает столько секунд.
func cool(k: float) -> void: age += k * Balance.ICE_EATS_FIRE

func _inside() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for m in Combat.fighters(self):
		if not m.alive(): continue
		var d := Vector2(m.global_position.x - global_position.x, m.global_position.z - global_position.z).length()
		if d <= radius + Balance.BODY_RADIUS * 0.5: out.append(m)
	return out
