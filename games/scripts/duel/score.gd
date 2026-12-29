class_name Score
extends RefCounted
## Считает, сколько раз маг применил каждый скилл и сколько раз попал по врагам. Для тренировки и итогов боя.
## Задел одним ударом двоих: это одно попадание, иначе вышло бы «три из двух».

static var ROWS: Array[Array] = [["bolt", "Снаряд"], ["fireball", "Фаербол"], ["pillar", "Столб огня"], ["flame", "Огнемёт"], ["blade", "Разрез"], ["vortex", "Вихрь"], ["gust", "Порыв"], ["drill", "Сверло"], ["sweep", "Взмах"], ["rift", "Рассечение"], ["wave", "Волна"], ["punch", "Удары"]]

## Эти сами никого не ранят: попаданий у них не считаем, только сколько раз пригодились.
const HELPERS: Array[String] = ["ice_wall", "ice_mode", "fire_mode", "goblin_heal", "goblin_rage"]

static func _static_init() -> void:
	for id: String in Spells.FILES: ROWS.insert(ROWS.size() - 1, [id, Kit.SKILLS[id][Kit.TITLE]])
	ROWS.append_array([["goblin_heal", "Лечение"], ["goblin_rage", "Ярость"]])       # это умеет только шаман

var used := {}
var hit := {}
var damage := 0.0
var slams := 0                        ## сколько раз враг из-за него ударился о камень
var _me: Mage
var _last := {}                       ## вид удара: тик, когда он попал в прошлый раз

func _init(me: Mage) -> void:
	_me = me
	clear()
	me.bolt_fired.connect(func(p: Projectile) -> void:
		used.bolt += 1.0
		p.burst.connect(func(_at: Vector3, _n: Vector3, m: Fighter) -> void: if me.against(m): hit.bolt += 1.0))
	me.blade_fired.connect(func(p: Projectile) -> void:
		var id: String = {Projectile.Kind.WAVE: "wave", Projectile.Kind.DRILL: "drill"}.get(p.kind, "blade")
		used[id] += 1.0
		_follow(p, id, [false]))
	me.swept.connect(func(got: Array[Fighter], _lit: bool) -> void:
		used.sweep += 1.0
		if got.any(me.against): hit.sweep += 1.0)
	me.rift_placed.connect(func(r: Rift) -> void:
		used.rift += 1.0
		r.struck.connect(func(got: Array[Fighter]) -> void: if got.any(me.against): hit.rift += 1.0))
	# вихрь считаем пойманным врагом один раз, сколько бы он его ни резал
	me.vortex_placed.connect(func(v: Vortex) -> void:
		used.vortex += 1.0
		var got := [false]
		v.cut.connect(func(m: Fighter) -> void: if me.against(m) and not got[0]: got[0] = true; hit.vortex += 1.0))
	me.spell_cast.connect(func(id: String) -> void: used[id] += 1.0)
	me.gusted.connect(func(_w: Array[Vector3]) -> void: used.gust += 1.0)
	me.fireball_thrown.connect(func(_p: Projectile) -> void: used.fireball += 1.0)
	me.pillar_placed.connect(func(_p: FirePillar) -> void: used.pillar += 1.0)
	me.punch_swung.connect(func(_i: int) -> void: used.punch += 1.0)
	me.punch_landed.connect(func(_m: Fighter, _i: int) -> void: if _once("punch"): hit.punch += 1.0)

## Разрез, волна или сверло. Колонна рассекла волну надвое: у обоих кусков попадание одно на двоих.
func _follow(p: Projectile, id: String, got: Array) -> void:
	p.sliced.connect(func(m: Fighter) -> void: if _me.against(m) and not got[0]: got[0] = true; hit[id] += 1.0)
	p.parted.connect(func(rest: Projectile) -> void: _follow(rest, id, got))

## С этого врага теперь тоже считаем.
func watch(foe: Fighter) -> void:
	foe.hurt.connect(_landed)
	if foe is Mage: (foe as Mage).shield_hit.connect(func(h: Hit) -> void: _landed(h, 0.0))

func _once(what: String) -> bool:
	var now := Engine.get_physics_frames()
	var first: bool = _last.get(what, -1) != now
	_last[what] = now
	return first

func clear() -> void:
	damage = 0.0
	slams = 0
	for r in ROWS: used[r[0]] = 0.0; hit[r[0]] = 0.0

func _landed(h: Hit, dealt: float) -> void:
	if h.source != _me: return
	damage += dealt
	if h.skill != "":
		if not h.again and _once(h.skill): hit[h.skill] += 1.0
		return
	match h.kind:
		Hit.Kind.FIREBALL: if _once("fireball"): hit.fireball += 1.0
		Hit.Kind.GUST: if _once("gust"): hit.gust += 1.0
		Hit.Kind.SLAM: slams += 1
		Hit.Kind.PILLAR: if _once("pillar"): hit.pillar += 1.0
		Hit.Kind.FLAME: if not h.ground and _once("flame"): hit.flame += Balance.FLAME_TICK

## Огнемёт считаем по времени: сколько секунд горел и сколько из них по врагу.
func tick(dt: float) -> void:
	if _me.flaming: used.flame += dt

func empty() -> bool: return used.values().all(func(x: float) -> bool: return x <= 0.0)

func part(id: String) -> float: return clampf(hit[id] / used[id], 0.0, 1.0) if used[id] > 0.0 else 0.0

func aims(id: String) -> bool: return not id in HELPERS or hit[id] > 0.0

func words(id: String) -> String:
	if used[id] <= 0.0: return "0"
	if not aims(id):
		var n := int(used[id])
		return "%d раз%s" % [n, "а" if n % 10 in [2, 3, 4] and not n % 100 in [12, 13, 14] else ""]
	if id == "flame": return ("%.1f из %.1f с" % [minf(hit.flame, used.flame), used.flame]).replace(".", ",")
	return "%d из %d" % [hit[id], used[id]]

func line() -> String:
	var out := PackedStringArray()
	for r in ROWS: if used[r[0]] > 0.0: out.append("%s %s" % [(r[1] as String).to_lower(), words(r[0])])
	if slams > 0: out.append("о камень %d" % slams)
	out.append("урон %d" % damage)
	return ", ".join(out)
