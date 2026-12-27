class_name WindStorm
extends Field
## Ураган вокруг мага, пока тот держит. В глазу бури, где он сам, тихо, остальных несёт по кругу и режет.
## Снаряды в нём гаснут, фаербол он закручивает и бросает во врага. Огонь и лёд, которые он захватил, несёт в себе.
## Отпустил: всех внутри швыряет наружу.

signal burst(got: Array[Fighter])     ## разлетелся
signal faded                          ## погас: хозяина сбили

const CHEST := Vector3.UP * Balance.CHEST

var spin := 0.0                       ## раскрутка, 0..1
var heat := 0.0                       ## сколько в нём огня и сколько льда, 0..1. Разом не бывает
var frost := 0.0
var over := false
var _tick := 0.25
var _bit := false                     ## уже кого-то задел: попадание за один каст считаем одно
var _balls := {}                      ## пойманный фаербол: сколько радиан он уже прошёл по кругу; INF, если отпущен

func radius() -> float: return lerpf(Balance.HURRICANE_RADIUS, Balance.HURRICANE_RADIUS_FULL, spin)
func hot() -> bool: return heat > 0.3 and not over
func cold() -> bool: return frost > 0.3 and not over
func covers(a: Vector3, b: Vector3, wide: float) -> bool: return not over and gap(global_position, a, b) < radius() + wide
func eats(kind: Projectile.Kind, _school: Spells.School) -> bool: return Balance.HURRICANE_EATS and kind in [Projectile.Kind.BOLT, Projectile.Kind.SHARD]

func warm(k: float, _who: Mage) -> void:
	if not Balance.WIND_FEEDS_FIRE: return
	var melt := minf(frost, k)
	frost -= melt; heat = minf(1.0, heat + k - melt)

func cool(k: float, _who: Mage) -> void:
	if not Balance.WIND_TAKES_ICE: return
	var out := minf(heat, k)
	heat -= out; frost = minf(1.0, frost + k - out)

## Чем ближе к середине, тем опаснее, и он ещё растёт.
func danger(me: Vector3, vel: Vector3, size: float) -> float:
	var worst := 0.0
	if over: return worst
	for k: float in [0.15, 0.4, 0.8]:
		var r := lerpf(Balance.HURRICANE_RADIUS, Balance.HURRICANE_RADIUS_FULL, minf(1.0, spin + k / Balance.HURRICANE_GROW)) + size + 0.4
		var dist := flat(me + vel * k - global_position - source.velocity * k).length()
		if dist < r: worst = maxf(worst, (3.0 + 2.0 * heat) * (1.25 - 0.6 * k) * (1.0 - dist / r) + 0.8)
	return worst

func _physics_process(dt: float) -> void:
	age += dt
	if over: return
	global_position = source.global_position
	spin = minf(1.0, spin + dt / Balance.HURRICANE_GROW)
	_gather(dt)
	if Balance.HURRICANE_EATS: _juggle(dt)
	_tick -= dt
	var bite := _tick <= 0.0
	if bite: _tick += 0.25
	for m in _inside():
		var to := flat(m.global_position - global_position)
		var d := maxf(to.length(), 0.05)
		var out := to / d
		# несёт по кругу и слегка затягивает: иначе на повороте вынесло бы наружу
		var way := out.cross(Vector3.UP) * Balance.HURRICANE_DRAG * minf(1.0, d / 1.5) - out * Balance.HURRICANE_PULL * d / radius()
		m.shove(way * lerpf(0.5, 1.0, spin) * (0.35 if m.shielded() else 1.0) * m.drawn * 7.0 * dt)
		if bite: _bite(m, Hit.make(Hit.Kind.VORTEX, Balance.HURRICANE_DPS * 0.25 * (Balance.BLADE_LIT if hot() else 1.0), source, m.chest() - out * m.hit_radius()), 0.25)

func _inside() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for m in Combat.fighters(self):
		if m != source and m.alive() and flat(m.global_position - global_position).length() < radius() + m.hit_radius() and not Combat.wall_between(self, global_position + CHEST, m.chest()): out.append(m)
	return out

func _bite(m: Fighter, h: Hit, part: float) -> void:
	h.breaks_cast = h.stagger > 0.0
	h.burns = hot()
	h.chill = Balance.HURRICANE_CHILL * part if cold() else 0.0
	h.skill = skill
	h.again = _bit
	if source.against(m): _bit = true
	m.take_hit(h)

## Что ураган захватил: режим хозяина, горящая земля, столб, наледь. Ушёл с них, и оно понемногу кончается.
func _gather(dt: float) -> void:
	heat = maxf(0.0, heat - Balance.HURRICANE_COOLS * dt)
	frost = maxf(0.0, frost - Balance.HURRICANE_COOLS * dt)
	match source.gale(true):
		1: warm(2.0, source)
		-1: cool(2.0, source)
	var far := radius() * 0.8
	for p in get_tree().get_nodes_in_group("pillars"):
		if (p as FirePillar).burning() and flat((p as FirePillar).global_position - global_position).length() < (p as FirePillar).radius + far: warm(Balance.HURRICANE_TAKES * dt, source)
	for q in Combat.fields(self):
		if q == self or not q.covers(global_position, global_position, far): continue
		if q.hot(): warm(Balance.HURRICANE_TAKES * dt, source)
		elif q.cold(): cool(Balance.HURRICANE_TAKES * dt, source)

## Фаерболы. Ветер подхватывает шар, несёт по кругу и отпускает по касательной, когда та смотрит на врага. Шар теперь хозяйский.
func _juggle(dt: float) -> void:
	for q in get_tree().get_nodes_in_group("projectiles"):
		var p := q as Projectile
		var to := flat(p.global_position - global_position)
		if p.kind != Projectile.Kind.FIREBALL or p.dead or _balls.get(p, 0.0) == INF: continue
		if not _balls.has(p):
			if to.length() > radius() + p.radius: continue
			_balls[p] = 0.0; p.source = source; p.vel *= Balance.GUST_BALL_SPEED; p.turned.emit()
			warm(0.6 * p.charge, source)
		var out := to.normalized() if to.length() > 0.1 else source.facing()
		var want := (out.cross(Vector3.UP) + out * clampf((radius() * 0.75 - to.length()) * 0.6, -0.8, 0.8)).normalized()
		var way := flat(p.vel).normalized()
		var most := Balance.HURRICANE_TURNS * dt
		var a := clampf(way.signed_angle_to(want, Vector3.UP), -most, most)
		p.vel = p.vel.rotated(Vector3.UP, a); p.rotate_y(a)
		p.life = maxf(p.life, 1.2)
		_balls[p] += p.vel.length() * dt / maxf(to.length(), 0.8)
		var aimed := Combat.fighters(self).any(func(m: Fighter) -> bool: return source.against(m) and m.alive() and way.angle_to(flat(m.global_position - p.global_position)) < 0.12)
		if _balls[p] > 1.2 and aimed or _balls[p] > TAU: _balls[p] = INF

## Отпустил: буря разлетается, и всех, кто внутри, швыряет наружу тем сильнее, чем туже она раскручена.
func release() -> void:
	if over: return
	var got := _inside()
	for m in got:
		var out := flat(m.global_position - global_position).normalized()
		var h := Hit.make(Hit.Kind.GUST, Balance.HURRICANE_SLAP * spin, source, m.chest() - out * m.hit_radius())
		h.push = out * Balance.HURRICANE_THROW * spin
		h.stagger = Balance.HURRICANE_STUN * spin
		h.heavy = hot() and spin >= Balance.HURRICANE_HEAVY_AT
		_bite(m, h, 1.0)
	over = true
	burst.emit(got)
	gone(1.5)

func fade() -> void:
	if over: return
	over = true
	faded.emit()
	gone(1.0)
