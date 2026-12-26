class_name Score
extends RefCounted
## Считает, сколько раз маг применил каждый скилл и сколько раз попал. Для тренировки и итогов боя.

const ROWS: Array[Array] = [["bolt", "Снаряд"], ["fireball", "Фаербол"], ["pillar", "Столб огня"], ["flame", "Огнемёт"], ["blade", "Разрез"], ["vortex", "Вихрь"], ["gust", "Порыв"], ["drill", "Сверло"], ["sweep", "Взмах"], ["rift", "Рассечение"], ["wave", "Волна"], ["punch", "Кулаки"]]

var used := {}
var hit := {}
var damage := 0.0
var slams := 0                        ## сколько раз враг из-за него ударился о камень
var _me: Mage

func _init(me: Mage, foe: Mage) -> void:
	_me = me
	clear()
	me.bolt_fired.connect(func(p: Projectile) -> void:
		used.bolt += 1.0
		p.burst.connect(func(_at: Vector3, _n: Vector3, m: Mage) -> void: if m == foe: hit.bolt += 1.0))
	me.blade_fired.connect(func(p: Projectile) -> void:
		var id: String = {Projectile.Kind.WAVE: "wave", Projectile.Kind.DRILL: "drill"}.get(p.kind, "blade")
		used[id] += 1.0
		p.sliced.connect(func(m: Mage) -> void: if m == foe: hit[id] += 1.0))
	me.swept.connect(func(got: Array[Mage], _lit: bool) -> void:
		used.sweep += 1.0
		if got.has(foe): hit.sweep += 1.0)
	me.rift_placed.connect(func(r: Rift) -> void:
		used.rift += 1.0
		r.struck.connect(func(got: Array[Mage]) -> void: if got.has(foe): hit.rift += 1.0))
	# вихрь считаем пойманным врагом один раз, сколько бы он его ни резал
	me.vortex_placed.connect(func(v: Vortex) -> void:
		used.vortex += 1.0
		var got := [false]
		v.cut.connect(func(m: Mage) -> void: if m == foe and not got[0]: got[0] = true; hit.vortex += 1.0))
	me.gusted.connect(func(_w: Array[Vector3]) -> void: used.gust += 1.0)
	me.fireball_thrown.connect(func(_p: Projectile) -> void: used.fireball += 1.0)
	me.pillar_placed.connect(func(_p: FirePillar) -> void: used.pillar += 1.0)
	me.punch_swung.connect(func(_i: int) -> void: used.punch += 1.0)
	me.punch_landed.connect(func(_m: Mage, _i: int) -> void: hit.punch += 1.0)
	foe.hurt.connect(_landed)
	foe.shield_hit.connect(func(h: Hit) -> void: _landed(h, 0.0))

func clear() -> void:
	damage = 0.0
	slams = 0
	for r in ROWS: used[r[0]] = 0.0; hit[r[0]] = 0.0

func _landed(h: Hit, dealt: float) -> void:
	if h.source != _me: return
	damage += dealt
	match h.kind:
		Hit.Kind.FIREBALL: hit.fireball += 1.0
		Hit.Kind.GUST: hit.gust += 1.0
		Hit.Kind.SLAM: slams += 1
		Hit.Kind.PILLAR: hit.pillar += 1.0
		Hit.Kind.FLAME: if not h.ground: hit.flame += Balance.FLAME_TICK

## Огнемёт считаем по времени: сколько секунд горел и сколько из них по врагу.
func tick(dt: float) -> void:
	if _me.flaming: used.flame += dt

func empty() -> bool: return used.values().all(func(x: float) -> bool: return x <= 0.0)

func part(id: String) -> float: return clampf(hit[id] / used[id], 0.0, 1.0) if used[id] > 0.0 else 0.0

func words(id: String) -> String:
	if used[id] <= 0.0: return "0"
	if id == "flame": return ("%.1f из %.1f с" % [minf(hit.flame, used.flame), used.flame]).replace(".", ",")
	return "%d из %d" % [hit[id], used[id]]

func line() -> String:
	var out := PackedStringArray()
	for r in ROWS: if used[r[0]] > 0.0: out.append("%s %s" % [(r[1] as String).to_lower(), words(r[0])])
	if slams > 0: out.append("о камень %d" % slams)
	out.append("урон %d" % damage)
	return ", ".join(out)
