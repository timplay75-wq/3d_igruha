class_name Arrow
extends Projectile
## Стрела лучника. Летит прямо и быстро, бьёт первого, в кого попала, и сбивает каст. Мана-щит её держит.
## Тяжёлая стрела и брошенное копьё (hard) прошибают мана-снаряд и ломают щит, а порыв их только роняет.
## Тяжёлая к тому же заряжена (charged): гасит в полёте всё, кроме полностью заряженного, пролетает сквозь огонь, лёд и вихрь
## и забирает их стихию: горящая поджигает, ледяная студит. Противная стихия сначала гасит прежнюю, как у ветра.
## Огонь её сжигает, порыв разворачивает, вихрь подхватывает. Встретила мана-снаряд: пропадают оба, а остальная магия ломает её и летит дальше.

var blow := {}                        ## урон, толчок и оглушение: числа выстрела
var snapped := false                  ## сломана в воздухе
var act := Knight.Act.SHOT            ## каким выстрелом пущена
var hard := false                     ## тяжёлая стрела или копьё: слабую магию прошибает, щит ломает

var stone := false                    ## камень гоблина: летит медленнее и в огне не горит
var charged := false                  ## выстрел сильного лучника, который он долго копил

static func speed_of(numbers: Dictionary) -> float: return numbers.get("flies", Balance.ARROW_SPEED)

## aside: на сколько градусов в сторону от взгляда.
static func loose(who: Fighter, numbers: Dictionary, aside := 0.0) -> Arrow:
	var p := Arrow.new()
	p.kind = Kind.BOLT                 # порыв, разрезы и ИИ видят в ней обычный снаряд
	p.source = who
	p.born = who.clock
	p.blow = numbers
	p.damage = numbers.damage
	if who is Knight: p.act = (who as Knight).act
	p.hard = numbers.get("hard", false)
	p.heavy = p.hard
	p.stone = numbers.get("stone", false)
	p.charged = p.act == Knight.Act.PIERCE
	p.vel = who.facing().rotated(Vector3.UP, deg_to_rad(aside)) * speed_of(numbers)
	p.radius = numbers.get("wide", Balance.ARROW_RADIUS)
	p.life = Balance.ARROW_RANGE / speed_of(numbers)
	# лучник у стены: стрела не должна родиться за ней
	p.position = who.chest() + who.facing() * maxf(0.0, Combat.free_distance(who, who.chest(), who.facing(), 0.7) - 0.05)
	who.get_parent().add_child(p)
	p.add_to_group("projectiles")
	p.reset_physics_interpolation()
	return p

func flimsy() -> bool: return true

func _physics_process(dt: float) -> void:
	if dead: return
	if Balance.VORTEX_BEND > 0.0: _draw_in(dt)
	var from := global_position
	var step := vel * dt
	var best := 2.0
	var target: Fighter = null
	var normal := -vel.normalized()
	var w := Combat.ray(self, from, from + step)
	if not w.is_empty():
		best = from.distance_to(w.position) / step.length()
		normal = w.normal
	for m in Combat.fighters(self):
		if m == source or not m.alive() or m.ghostly() or not Balance.KNIGHT_HITS_OWN and not source.against(m): continue
		var t := _sweep(from, step, m.global_position, radius + m.hit_radius())
		if t < best: best = t; target = m; normal = (from + step * t - m.chest()).normalized()
	life -= dt
	var to := from + step * minf(best, 1.0)
	var by := Combat.eaten_by(self, from, to, radius, Kind.BOLT, Spells.School.MANA)
	if charged:
		if by and (by.hot() or by.cold()): by = null
		_soak(from, to)
	else:
		var v := Combat.vortex_on_way(self, from, to)
		burnt = not stone and (_in_fire(from, to) or v != null and v.hot() or by != null and by.hot())
		if v: eaten = not burnt
	if by: eaten = not burnt
	if burnt or eaten or _meets(from, step, dt): best = minf(best, 0.5); target = null; normal = Vector3.UP
	global_position = from + step * minf(best, 1.0)
	if best <= 1.0 and _sent_back(target): return
	if best <= 1.0: _burst(normal, target)
	elif life <= 0.0: _burst(Vector3.UP, null)

## Горящая земля и струя огнемёта. Над самым краем огня она проскочит.
func _in_fire(from: Vector3, to: Vector3) -> bool:
	_fire += Combat.fire_on_way(self, from, to)
	return _fire > Balance.ARROW_BURNS or Combat.fighters(self).any(func(m: Fighter) -> bool: return m is Mage and (m as Mage).in_flame(to, radius))

## Встретила в воздухе магию, неважно чью.
func _meets(from: Vector3, step: Vector3, dt: float) -> bool:
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p == self or p.dead or p.flimsy(): continue
		if p.cuts():
			if not p._reaches(p.global_position, p.vel.normalized(), p.vel.length() * dt, from, Balance.ARROW_MEETS): continue
		elif _sweep(from, step - p.vel * dt, p.global_position, p.radius + Balance.ARROW_MEETS) > 1.0: continue
		if breaks(p): continue
		if p.kind == Kind.BOLT: p.shatter()
		if p.kind == Kind.FIREBALL and not stone: burnt = true
		else: snapped = true
		return true
	return false

## Встретилась с чужой магией. Да, если летит дальше. Магию своих она не гасит, но стихию берёт и у неё.
func breaks(p: Projectile) -> bool:
	if not charged:
		if not hard or p.form() != Laws.Form.DART or p.might() > Balance.ARROW_PIERCES: return false
		p.shatter()
		return true
	if _met.has(p): return true
	var foe := not is_instance_valid(p.source) or source.against(p.source)
	if foe and (p.charge >= Balance.FULL_AT or p.might() > Balance.CHARGED_BREAKS): return false
	_met.append(p)
	_take(p.heat() if p.heat() != 0 else p.tint)
	if foe and p.form() == Laws.Form.BALL: p.fizzle()
	elif foe: p.shatter()
	return true

## Пролетела сквозь горящую землю, стену огня, струю, наледь или вихрь.
func _soak(from: Vector3, to: Vector3) -> void:
	if not lit and Combat.fire_across(self, from, to, radius): _take(1)
	elif not iced and Combat.ice_across(self, from, to, radius, false): _take(-1)

func _take(what: int) -> void:
	if what == 0 or not Balance.CHARGED_TAKES: return
	if what > 0 and not lit: catch_fire()
	elif what < 0 and not iced: ice_over()

## Тяжёлую порыв не разворачивает, а роняет.
func turn_back(who: Mage, dir: Vector3) -> void:
	if hard: shatter()
	else: super(who, dir)

func shatter() -> void:
	snapped = true
	_burst(Vector3.UP, null)

func _burst(normal: Vector3, target: Fighter) -> void:
	dead = true
	remove_from_group("projectiles")
	burst.emit(global_position, normal, target)
	if target:
		var h := Hit.make(Hit.Kind.ARROW, blow.damage, source, global_position)
		h.push = vel.normalized() * blow.push
		h.stagger = blow.stagger
		h.heavy = hard
		h.burns = lit
		if iced: h.chill = Balance.CHARGED_CHILL
		target.take_hit(h)
	queue_free()
