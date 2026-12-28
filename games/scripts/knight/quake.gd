class_name Quake
extends Node3D
## Волна по земле от удара молота. Расходится кругом, каждого задевает один раз, к краю слабеет, камни её держат.
## Летящую магию гасит так же, как сам молот.

var who: HammerKnight
var blow := {}
var age := 0.0
var _got: Array[Fighter] = []
var _met: Array[Projectile] = []

static func strike(k: HammerKnight, at: Vector3, numbers: Dictionary) -> Quake:
	var q := Quake.new()
	q.who = k
	q.blow = numbers
	q.position = Place.flat(at)
	k.get_parent().add_child(q)
	q.reset_physics_interpolation()
	return q

func radius() -> float: return Balance.QUAKE_RADIUS * minf(1.0, age / Balance.QUAKE_TIME)

func _physics_process(dt: float) -> void:
	age += dt
	var r := radius()
	var mid := global_position + Vector3.UP * Balance.CHEST
	for m in Combat.fighters(self):
		if m == who or not m.alive() or _got.has(m) or not Balance.KNIGHT_HITS_OWN and not who.against(m): continue
		var to := Place.flat(m.global_position - global_position)
		var d := maxf(0.0, to.length() - m.hit_radius())
		if d > r or Combat.wall_between(self, mid, m.chest()): continue
		_got.append(m)
		var way := to.normalized() if to.length() > 0.1 else who.facing()
		var h := Hit.make(Hit.Kind.SWORD, blow.damage * lerpf(1.0, Balance.QUAKE_EDGE, d / Balance.QUAKE_RADIUS), who, m.chest() - way * m.hit_radius())
		h.push = way * blow.push
		h.stagger = blow.stagger
		h.heavy = true
		who.blow_landed.emit(m, Knight.Act.CHOP)
		m.take_hit(h)
	if Balance.HAMMER_MIGHT > 0.0:
		for n in get_tree().get_nodes_in_group("projectiles"):
			var p := n as Projectile
			if p.dead or _met.has(p) or not who.against(p.source) or Field.gap(p.global_position, global_position, global_position) > r + p.radius: continue
			_met.append(p)
			var at := p.global_position
			if Laws.swat(p, Balance.HAMMER_MIGHT): who.swatted.emit(at)
	if age >= Balance.QUAKE_TIME: queue_free()
