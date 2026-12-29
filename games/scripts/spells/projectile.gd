class_name Projectile
extends Node3D
## Мана-снаряд, фаербол, разрез, волна, сверло или снаряд скилла. Проверяет путь отрезком, поэтому не проскакивает сквозь врага.
## Здесь только полёт и попадания. Что бывает при встрече с другим заклинанием, решают общие правила: Laws.
## Фаербол летит прямо, но рядом с врагом взрывается сам. Снаряд слегка доворачивает к врагу, а над горящей землёй сгорает.
## Разрез это широкая дуга: режет всех на пути и летит дальше. Волна это сильный разрез, сверло узкое и крепкое.
## Вихрь загибает к себе путь всего, что летит рядом, а разрез ещё и сбивает с пути. Порыв ветра разворачивает снаряд и фаербол.

enum Kind { BOLT, FIREBALL, BLADE, WAVE, DRILL, SHARD }

signal burst(at: Vector3, normal: Vector3, target: Fighter)
signal sliced(m: Fighter)              ## разрез прошёл по врагу и летит дальше
signal caught_fire                     ## разрез загорелся
signal iced_over                       ## разрез стал ледяным
signal went_out                        ## горящий погас или ледяной растаял
signal turned                          ## ветер сбил с пути
signal grew                            ## ветер раздул фаербол
signal weakened                        ## погасил что-то по пути и ослаб
signal clashed(at: Vector3)            ## столкнулся в воздухе с чужим снарядом
signal steamed(at: Vector3)            ## лёд прошёл сквозь огонь
signal parted(rest: Projectile)        ## колонна рассекла волну надвое: это второй кусок

var kind := Kind.BOLT
var charge := 0.0
var vel := Vector3.ZERO
var radius := 0.2
var life := 1.0
var source: Fighter                    ## маг, а у стрелы лучник
var born := 0.0
var dead := false
var own := {}                          ## чем этот снаряд отличается от своей формы: ключи из Laws.PLAIN
var burnt := false                     ## сгорел над горящей землёй
var eaten := false                     ## пропал в вихре
var lit := false                       ## разрез горит
var iced := false                      ## разрез ледяной: морозит
var twins := {}                        ## один счёт на все разрезы веера: сколько из них уже резало эту цель
var school := Spells.School.MANA
# SHARD: обычный снаряд скилла из своего файла. Летит прямо и бьёт в одного, числа ему задаёт скилл
var skill := ""
var damage := 0.0
var chill := 0.0
var bind := 0.0
var freeze := 0.0
var burns := false
var push := 2.0
var stagger := 0.0
var heavy := false                     ## ломает щит
var force := Balance.BOLT_MIGHT        ## сила целого снаряда, см. might
var tint := 0                          ## мана-снаряд в режиме хозяина: 1 огненный, -1 ледяной, 0 обычный
var deep := false                      ## ледяной ветер при двойном льде: с осколками внутри, медленнее, бьёт и морозит сильнее, оставляет наледь
var trace := 0.0                       ## какой след изо льда оставит там, где разбился, м
var trace_slows := false               ## и держит ли он за ноги
var left := 1.0                        ## сколько от неё осталось
var power := 1.0                       ## сколько силы осталось у разреза
var boom := 1.0                        ## во сколько раз шире взрыв: ветер раздул
var proof := false                     ## сейчас сам взрывает чужое: волна этого взрыва его не гасит
var wide := 1.0                        ## фаербол в режиме крупнее или мельче обычного, и взрыв тоже
var bang := 1.0                        ## и во сколько раз шире взрыв от режима
var _fire := 0.0                       ## сколько метров снаряд уже пролетел над ней
var _laid := 0.0                       ## и где оставил последний след
var _gone := 0.0                       ## сколько метров прошёл разрез: на первых он раскрывается
var _share := 1.0                      ## какая доля ширины осталась у куска волны
var _met: Array[Node] = []             ## кого разрез уже рассёк и какой вихрь его уже отклонил

## dir: куда лететь; не задано, туда, куда смотрит хозяин.
static func spawn(src: Mage, k: Kind, c: float, dir := Vector3.ZERO) -> Projectile:
	if dir == Vector3.ZERO: dir = src.facing()
	var p := Projectile.new()
	p.kind = k; p.charge = c; p.source = src; p.born = src.clock
	if k == Kind.BOLT:
		p.vel = dir * Balance.BOLT_SPEED
		p.radius = Balance.BOLT_RADIUS
		p.life = Balance.BOLT_LIFE
		if Balance.MODE_BOLTS: p.tint = {Mage.Mode.FIRE: 1, Mage.Mode.ICE: -1}.get(src.mode, 0)
	elif p.cuts():
		var speed: float = {Kind.BLADE: Balance.BLADE_SPEED, Kind.WAVE: Balance.WAVE_SPEED, Kind.DRILL: Balance.drill_speed(c)}[k]
		p.vel = dir * speed
		p.radius = p._shape().x
		p.life = {Kind.BLADE: Balance.BLADE_RANGE, Kind.WAVE: Balance.WAVE_RANGE, Kind.DRILL: Balance.DRILL_RANGE}[k] / speed
	else:
		p.vel = dir * Balance.fireball_speed(c)
		p.wide = src.size(Spells.School.FIRE)
		p.radius = Balance.fireball_radius(c) * p.wide
		p.bang = src.blast()
		p.life = 2.6
	if p.cuts():
		p.school = Spells.School.WIND
		p.lit = src.mode == Mage.Mode.FIRE and Balance.WIND_FEEDS_FIRE and Balance.MODE_WIND
		p.iced = src.mode == Mage.Mode.ICE and Balance.WIND_TAKES_ICE and Balance.MODE_WIND
		p.deep = p.iced and src.deep() and Balance.DEEP_GALE
		if p.deep:
			var slow := Balance.DEEP_DRILL_SPEED if k == Kind.DRILL else Balance.DEEP_GALE_SPEED
			p.vel *= slow; p.life /= slow
		# картинка и звук подключатся сразу после рождения, поэтому им говорим в конце кадра
		if p.lit: p.caught_fire.emit.call_deferred()
		if p.iced: p.iced_over.emit.call_deferred()
	elif k == Kind.FIREBALL: p.school = Spells.School.FIRE
	return p._enter(src, dir, src.chest())

## Снаряд скилла из своего файла. set_up: значения его полей, например {vel = ..., radius = ..., life = ..., damage = ..., school = ...}.
static func shard(src: Mage, id: String, set_up: Dictionary, from := Vector3.INF) -> Projectile:
	var p := Projectile.new()
	p.kind = Kind.SHARD; p.skill = id; p.source = src; p.born = src.clock
	for k: String in set_up: p.set(k, set_up[k])
	return p._enter(src, p.vel.normalized(), src.chest() if from == Vector3.INF else from)

func _enter(src: Mage, dir: Vector3, from: Vector3) -> Projectile:
	var p := self
	# рука у стены: снаряд не должен родиться за ней
	var free := Combat.free_distance(src, from, dir, 0.62)
	p.position = from + dir * maxf(0.0, free - 0.05)
	src.get_parent().add_child(p)
	p.add_to_group("projectiles")
	p.reset_physics_interpolation()
	return p

## Радиус взрыва фаербола: заряд, режим хозяина и ветер, если раздул.
func blast() -> float: return Balance.fireball_blast(charge) * bang * boom

## Режет насквозь, а не бьёт в одного.
func cuts() -> bool: return form() == Laws.Form.CUT
func form() -> Laws.Form: return trait_of("form")
## Свойство для правил: своё или обычное для формы.
func trait_of(what: String) -> Variant: return own[what] if own.has(what) else Laws.of(kind, what)
## Огонь в нём (1), лёд (-1) или ничего (0).
func heat() -> int:
	if cuts(): return 1 if lit else -1 if iced else 0
	return {Spells.School.FIRE: 1, Spells.School.ICE: -1}.get(school, 0)
## Обычная стрела: ломается о любую магию, а сама её не гасит.
func flimsy() -> bool: return false

## Половина ширины дуги у руки, половина раскрытой, и на скольких метрах она раскрывается.
func _shape() -> Vector3:
	match kind:
		Kind.WAVE: return Vector3(Balance.WAVE_BIRTH, Balance.WAVE_WIDTH * _share * _broad(), Balance.WAVE_OPEN)
		Kind.DRILL: return Vector3(Balance.DRILL_RADIUS, Balance.DRILL_RADIUS, 1.0)
	return Vector3(Balance.BLADE_BIRTH, Balance.BLADE_WIDTH * _broad(), Balance.BLADE_OPEN)
## Ледяной ветер при двойном льде шире.
func _broad() -> float: return Balance.DEEP_GALE_WIDE if deep and iced else 1.0

func _physics_process(dt: float) -> void:
	if dead: return
	if trait_of("bends"): _bend(dt)
	if Balance.VORTEX_BEND > 0.0 and not trait_of("steady"): _draw_in(dt)
	var from := global_position
	var step := vel * dt
	if trait_of("parts") and Balance.WAVE_ROUND: _part(vel.normalized(), step.length()); from = global_position
	if cuts(): _slash(from, vel.normalized(), step.length(), dt); return
	var best := 2.0
	var target: Fighter = null
	var normal := -vel.normalized()
	var wall := {}
	var nose := radius * 0.6
	var w := Combat.ray(self, from, from + step + vel.normalized() * nose)
	if not w.is_empty():
		wall = w
		best = clampf((from.distance_to(w.position) - nose) / step.length(), 0.0, 1.0)
		normal = w.normal
	for m in Combat.fighters(self):
		if m == source or not m.alive() or m.ghostly(): continue
		var t := _sweep(from, step, m.global_position, radius + m.hit_radius())
		if t < best: best = t; target = m; wall = {}; normal = (from + step * t - m.chest()).normalized()
	if kind == Kind.FIREBALL and target == null:
		for m in Combat.fighters(self):
			if not source.against(m) or not m.alive() or m.ghostly(): continue
			var t := _passes(from, step, m)
			if t < best: best = t; wall = {}; normal = (from + step * t - m.chest()).normalized()
	if best > 1.0 and Balance.SHOTS_MEET and _meets_shot(from, step, dt): return
	life -= dt
	var icy := heat() < 0                                                # сквозь огонь лёд платит силой, а не сгорает сразу
	if best > 1.0 and icy and _through_fire(from, from + step): best = 0.5; normal = Vector3.UP; burnt = true
	if kind == Kind.BOLT and Balance.FIRE_STOPS_BOLTS and best > 1.0:
		_fire += Combat.fire_on_way(self, from, from + step)
		if _fire > Balance.PILLAR_RADIUS: best = 1.0; normal = Vector3.UP; burnt = true
	var v := Combat.vortex_on_way(self, from, from + step) if best > 1.0 else null
	if v and Laws.swallowed(self, v): best = 0.5; normal = Vector3.UP; eaten = true
	var by := Combat.eaten_by(self, from, from + step, radius, kind, school) if best > 1.0 and not icy else null
	if by: best = 0.5; normal = Vector3.UP; eaten = true; burnt = by.hot()
	if best <= 1.0:
		global_position = from + step * best
		if _sent_back(target): return
		if best <= 1.0 and not wall.is_empty() and kind != Kind.FIREBALL: Combat.hit_stone(wall, Balance.BOLT_DAMAGE if kind == Kind.BOLT else damage, school, source)
		_burst(normal, target)
	elif life <= 0.0:
		_burst(Vector3.UP, null)
	else:
		global_position = from + step

## Шаг разреза. О стену он ударяется серединой, а не краем.
func _slash(from: Vector3, dir: Vector3, far: float, dt: float) -> void:
	_gone += far
	var shape := _shape()
	radius = lerpf(shape.x, shape.y, minf(1.0, _gone / shape.z)) * (lerpf(0.55, 1.0, power) if trait_of("thins") else 1.0)
	var w := Combat.ray(self, from, from + dir * (far + 0.15))
	if not w.is_empty(): far = maxf(0.0, from.distance_to(w.position) - 0.15)
	_brush(from, from + dir * far)
	if Laws.mixes(1) and _through_flame(from + dir * far): global_position = from + dir * far; _burst(Vector3.UP, null); return
	if not lit and Combat.fire_across(self, from, from + dir * far, radius): catch_fire()
	elif not iced and Combat.ice_across(self, from, from + dir * far, radius, false): ice_over()
	for m in Combat.fighters(self):
		if m == source or not m.alive() or m.ghostly() or _met.has(m) or not _reaches(from, dir, far, m.global_position, m.hit_radius()): continue
		if Combat.wall_between(self, from, m.chest()): continue
		_met.append(m)
		var due := _due(m)
		if due <= 0.0: continue
		var h := Hit.make(Hit.Kind.BLADE, _bite() * power * due * (Balance.BLADE_LIT if lit else Balance.DEEP_GALE_BITE if deep and iced else 1.0), source, m.chest() - dir * m.hit_radius())
		h.push = dir * due * trait_of("push") * (charge if kind == Kind.DRILL else 1.0)
		h.burns = lit
		h.skill = skill
		h.full = charge >= Balance.FULL_AT
		h.chill = due * trait_of("chill") * Balance.ICED_CHILL * (Balance.DEEP_GALE_CHILL if deep else 1.0) if iced else 0.0
		if kind == Kind.DRILL: h.heavy = charge >= Balance.DRILL_HEAVY_AT; h.stagger = 0.3 * charge
		sliced.emit(m)
		m.take_hit(h)
	life -= dt
	global_position = from + dir * far
	if deep and iced and _gone - _laid > trait_of("gap"):
		_laid = _gone
		IceTrace.leave(source as Mage, global_position, trait_of("trace"), trait_of("grips"))
	if not w.is_empty(): Combat.hit_wind(w, _bite() * power * _due(w.collider), lit, source); _burst(w.normal, null)
	elif life <= 0.0: _burst(Vector3.UP, null)
	elif not _clash(from, dir, far) and not trait_of("steady"): _through_vortex()

## Волна дошла до колонны: камень прорезает в ней дыру, а куски по бокам летят дальше сами по себе. Один остаётся этим снарядом, второй новый.
func _part(dir: Vector3, far: float) -> void:
	var from := global_position
	if not Place.now.maze and Place.now.over(from, 2.0) > 0.0: return            # у края круглого двора её гасит стена
	var side := dir.cross(Vector3.UP)
	var n := maxi(3, ceili(radius / 0.2))
	var stone := {}
	var runs: Array[Vector2] = []                                               # свободные промежутки поперёк: от, до
	var open := false
	for i in range(-n, n + 1):
		var u := float(i) / n
		var at := from + (side * u - dir * u * u * 0.42) * radius
		var w := Combat.ray(self, at - dir * minf(0.6, _gone), at + dir * 1.8)
		if stone.is_empty() and not w.is_empty() and (w.position - at).dot(dir) < far + 0.15: stone = w
		if w.is_empty() and open: runs[-1].y = u
		elif w.is_empty(): runs.append(Vector2(u, u))
		open = w.is_empty()
	runs.assign(runs.filter(func(r: Vector2) -> bool: return (r.y - r.x) * radius > 0.7))
	if stone.is_empty() or runs.is_empty(): return
	runs.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y - a.x > b.y - b.x)
	Combat.hit_wind(stone, _bite() * power, lit, source)
	_gone = maxf(_gone, _shape().z)
	var whole := radius
	for i in mini(2, runs.size()):
		var p := self if i == 0 else Projectile.new()
		if i == 1:
			for k: String in ["kind", "vel", "life", "source", "born", "power", "school", "lit", "iced", "deep", "own", "_gone", "_met"]: p.set(k, get(k))
			source.get_parent().add_child(p)
			p.add_to_group("projectiles")
		p.radius = (runs[i].y - runs[i].x) * 0.5 * whole
		p._share = p.radius / (Balance.WAVE_WIDTH * _broad() * lerpf(0.55, 1.0, power))
		p.global_position = from + side * (runs[i].x + runs[i].y) * 0.5 * whole
		p.reset_physics_interpolation()
		if i == 0: turned.emit()
		else: parted.emit(p)

## Задела ли дуга круг r вокруг точки, пройдя far метров.
func _reaches(from: Vector3, dir: Vector3, far: float, at: Vector3, r: float) -> bool:
	var to := at - from
	var along := to.x * dir.x + to.z * dir.z
	return along > -r and along < far + r and absf(to.x * dir.z - to.z * dir.x) < radius + r

## Разрез встретил в воздухе чужой снаряд или любой фаербол. Да, если сам при этом пропал.
func _clash(from: Vector3, dir: Vector3, far: float) -> bool:
	if not Balance.WIND_CLASH: return false
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		var ball := p.form() == Laws.Form.BALL
		if p == self or p.dead or p.cuts() or _met.has(p) or ball and not Laws.mixes(1) or not ball and p.source == source or not _reaches(from, dir, far, p.global_position, p.radius + 0.25): continue
		_met.append(p)
		if p.flimsy():
			if not (p as Arrow).breaks(self): p.shatter()
			if dead: return true
			continue
		proof = true
		var spent := Laws.meet(self, p, global_position)
		proof = false
		if spent: _burst(Vector3.UP, null); return true
	return false

## Пролетая над зоной, забирает немного её самой. С каждой один раз.
func _brush(from: Vector3, to: Vector3) -> void:
	for q in Combat.fields(self):
		if _met.has(q) or q is IceWall or not (q.hot() or q.breaks() or q is Steam) or not q.covers(from, to, radius): continue
		_met.append(q)
		Laws.brush(self, q)

## Влетел в чужую струю огнемёта. Да, если в ней и остался. С каждой струёй один раз.
func _through_flame(to: Vector3) -> bool:
	for n in Combat.fighters(self):
		var m := n as Mage
		if m == null or m == source or not m.flaming or _met.has(m.visual()) or not m.in_flame(to, radius * (0.5 if cuts() else 1.0)): continue
		_met.append(m.visual())
		if Laws.into_jet(self, m, to): return true
	return false

## Лёд влетел в огонь: в стену, кольцо, горящую землю, струю. С каждого огня платит один раз. Да, если растаял.
func _through_fire(from: Vector3, to: Vector3) -> bool:
	for q in Combat.fields(self):
		if _met.has(q) or not q.hot() or q.might() <= 0.0 or not q.covers(from, to, radius): continue
		_met.append(q)
		if Laws.cross_fire(self, q, to): return true
	return _through_flame(to)

## Какая доля причитается цели от этого разреза. Веер режет её первым целиком, вторым вполсилы, остальные проходят даром. Одиночный всегда первый.
func _due(m: Object) -> float:
	var n: int = twins.get(m, 0)
	twins[m] = n + 1
	return Balance.BLADE_FAN_DUE[mini(n, Balance.BLADE_FAN_DUE.size() - 1)]

## Сколько урона несёт разрез, без огня и ослаблений.
func _bite() -> float: return {Kind.BLADE: Balance.BLADE_DAMAGE, Kind.WAVE: Balance.WAVE_DAMAGE, Kind.DRILL: Balance.drill_damage(charge)}[kind]

## Ветер забирает стихию того, с чем встретился, если правила это разрешают и такой в нём ещё нет.
func take(what: int) -> void:
	if what == 0 or what == heat() or not Laws.mixes(what): return
	if what > 0: catch_fire()
	else: ice_over()

## Разрез прошёл сквозь огонь. Ледяной сначала просто тает.
func catch_fire() -> void:
	if iced: iced = false; went_out.emit(); return
	lit = true
	caught_fire.emit()

## И сквозь лёд. Горящий сначала просто гаснет.
func ice_over() -> void:
	if lit: lit = false; went_out.emit(); return
	iced = true
	iced_over.emit()

## Холод достал снаряд в воздухе: фаербол теряет заряд и гаснет, огненный осколок гаснет сразу.
func cool(k: float) -> void:
	if heat() > 0 and not cuts() and (form() != Laws.Form.BALL or wear(k)): fizzle()

## Рядом взорвался огонь: ледяной осколок слабеет или тает.
func scald(k: float) -> void: if heat() < 0 and not cuts() and wear(k): burnt = true; _burst(Vector3.UP, null)

# ------------------------------------------------------------ сила: кто кого гасит
## Сколько в нём силы. 1 это почти полный фаербол. Заряд, режим хозяина и всё, что снаряд уже погасил, в счёт входят.
func might() -> float:
	return _whole() * left * power * ((source as Mage).power(school) if source is Mage else 1.0)
## Сила целого, без режима.
func _whole() -> float: return force if kind == Kind.SHARD else lerpf(trait_of("might").x, trait_of("might").y, charge)

## Отдаёт столько силы: фаербол теряет заряд и мельчает, осколок слабеет. Да, если ничего не осталось.
func wear(k: float) -> bool:
	if source is Mage: k /= maxf(0.1, (source as Mage).power(school))
	if cuts():
		power -= k / (_whole() * trait_of("tough"))
		if power < 0.12: return true
		weakened.emit()
		return false
	if kind == Kind.FIREBALL:
		if charge + Balance.BALL_MIGHT <= k: charge = 0.0; return true
		charge = maxf(0.0, charge - k)
		_resize()
	elif kind == Kind.SHARD:
		left -= k / (force * trait_of("tough"))
		if left < 0.05: return true
		scale = Vector3.ONE * lerpf(0.55, 1.0, left)
	else: return true                      # мана-снаряд целиком или никак
	weakened.emit()
	return false

## Размер шара по тому, сколько в нём сейчас огня.
func _resize() -> void:
	var was := radius / scale.x
	radius = Balance.fireball_radius(charge) * wide * sqrt(boom)
	scale = Vector3.ONE * radius / was

## Ветер такой силы раздул шар: растёт заряд, а у полного взрыв становится шире.
func fan(k: float) -> void:
	k *= Balance.FAN_GROWS
	var room := minf(k, 1.0 - charge)
	charge += room
	boom = maxf(boom, minf(Balance.CLASH_SIZE, boom + (k - room) * 0.8))
	_resize()
	grew.emit()

## Встретил в воздухе чужой снаряд. Да, если сам при этом пропал. Стрелы и разрезы разбираются сами.
func _meets_shot(from: Vector3, step: Vector3, dt: float) -> bool:
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p == self or p.dead or p.cuts() or p.flimsy() or not is_instance_valid(p.source) or not source.against(p.source): continue
		var t := _sweep(from, step - p.vel * dt, p.global_position, radius + p.radius + Balance.SHOTS_GAP)
		if t > 1.0: continue
		var at := from + step * t
		clashed.emit(at.lerp(p.global_position, 0.5))
		if Laws.meet(self, p, at): return true
	return false

## Пропал, встретив чужое. Два огня взрываются, а мана и лёд огонь гасят.
func perish(by: Projectile) -> void:
	if form() != Laws.Form.BALL or by.heat() <= 0: eaten = true
	_burst(Vector3.UP, null)

## Погас тихо, без взрыва.
func fizzle() -> void: eaten = true; _burst(Vector3.UP, null)

## Разрез достал это в воздухе: снаряд гаснет, фаербол рвётся шире обычного.
func shatter() -> void:
	if form() == Laws.Form.BALL: boom = Balance.CLASH_SIZE
	else: eaten = true
	_burst(Vector3.UP, null)

## Вихрь закручивает разрез и выбрасывает в случайную сторону, но не прямо назад.
func _through_vortex() -> void:
	for v in Combat.vortexes(self):
		if _met.has(v) or v.fuse >= 0.0 or Vector2(v.global_position.x - global_position.x, v.global_position.z - global_position.z).length() > v.radius(): continue
		_met.append(v)
		veer(randf_range(0.6, 2.4) * (1.0 if randf() < 0.5 else -1.0))
		# сбивает с пути уже самый край вихря, поэтому и лёд с огнём разрез забирает отсюда же
		if heat() == 0: take(-1 if v.cold() else 1 if v.hot() else 0)

## Разрез сбили с пути. Хозяин у него прежний.
func veer(angle: float) -> void:
	vel = vel.rotated(Vector3.UP, angle)
	rotate_y(angle)
	life = maxf(life, 3.5 / vel.length())
	turned.emit()

## Вихрь притягивает всё, что летит рядом: путь загибается к нему, скорость та же.
func _draw_in(dt: float) -> void:
	for v in Combat.vortexes(self):
		var to := Vector3(v.global_position.x - global_position.x, 0, v.global_position.z - global_position.z)
		var a := vel.signed_angle_to(to, Vector3.UP)
		if to.length() > Balance.VORTEX_CATCH or _met.has(v) or absf(a) > 2.0: continue
		var most := vel.length() / Balance.VORTEX_BEND * lerpf(1.0, 0.35, to.length() / Balance.VORTEX_CATCH) * dt
		a = clampf(a, -most, most)
		vel = vel.rotated(Vector3.UP, a)
		rotate_y(a)

## Порыв ветра: летит туда, куда дует, и теперь принадлежит тому, кто дунул.
func turn_back(who: Mage, dir: Vector3) -> void:
	var was := vel
	vel = dir * vel.length() * Balance.GUST_BALL_SPEED
	rotate_y(was.signed_angle_to(vel, Vector3.UP))
	source = who
	life = maxf(life, 1.2)
	turned.emit()

## Попал в идеальный щит: летит обратно в того, кто стрелял.
func _sent_back(target: Fighter) -> bool:
	if not target is Mage or not (target as Mage).perfect.returns(self): return false
	var to := source.global_position - global_position
	to.y = 0
	turn_back(target as Mage, to.normalized() if source.alive() and to.length() > 0.3 else -vel.normalized())
	return true

## Через сколько секунд он, летя как сейчас, заденет круг body вокруг spot. INF: за soon секунд не заденет.
func reaches_in(spot: Vector3, body: float, soon: float) -> float:
	var wide := maxf(radius, _shape().y * (lerpf(0.55, 1.0, power) if trait_of("thins") else 1.0)) if cuts() else radius
	if kind == Kind.FIREBALL: wide += blast() * Balance.FIREBALL_NEAR
	var t := _sweep(global_position, vel * soon, spot, wide + body) * soon
	return t if t <= minf(soon, life) else INF

## Доворот снаряда. Рывок, щит и колонна всё ещё спасают, а шаг в сторону уже не всегда.
func _bend(dt: float) -> void:
	var near := deg_to_rad(Balance.BOLT_TURN_CONE)
	var turn := 0.0
	for m in Combat.fighters(self):
		if not source.against(m) or not m.alive(): continue
		var to := m.global_position - global_position
		to.y = 0
		var a := vel.angle_to(to)
		if a >= near or Combat.wall_between(self, global_position, m.chest()): continue
		near = a
		turn = vel.signed_angle_to(to, Vector3.UP)
	var most := deg_to_rad(Balance.BOLT_TURN) * dt
	turn = clampf(turn, -most, most)
	vel = vel.rotated(Vector3.UP, turn)
	rotate_y(turn)

## Фаербол поравнялся с врагом и дальше только удаляется: если до него близко, взрываемся здесь.
func _passes(from: Vector3, step: Vector3, m: Fighter) -> float:
	var o := Vector2(m.global_position.x - from.x, m.global_position.z - from.z)
	var d := Vector2(step.x, step.z)
	var t := o.dot(d) / d.length_squared()
	if t <= 0.0 or t > 1.0: return 2.0
	var gap := (o - d * t).length() - m.hit_radius()
	if gap > blast() * Balance.FIREBALL_NEAR: return 2.0
	return 2.0 if Combat.wall_between(self, from, m.chest()) else t

## Когда отрезок входит в круг (в долях шага). 2.0 = не входит.
static func _sweep(from: Vector3, step: Vector3, c: Vector3, r: float) -> float:
	var o := Vector2(from.x - c.x, from.z - c.z)
	var d := Vector2(step.x, step.z)
	var cc := o.dot(o) - r * r
	if cc <= 0.0: return 0.0
	var a := d.dot(d)
	var b := o.dot(d)
	if b >= 0.0: return 2.0
	var disc := b * b - a * cc
	if disc < 0.0: return 2.0
	var t := (-b - sqrt(disc)) / a
	return t if t <= 1.0 else 2.0

func _burst(normal: Vector3, target: Fighter) -> void:
	dead = true
	remove_from_group("projectiles")
	burst.emit(global_position, normal, target)
	if kind == Kind.BOLT:
		if target:
			var h := Hit.make(Hit.Kind.BOLT, Balance.BOLT_DAMAGE, source, global_position)
			h.push = vel.normalized() * 1.6
			if tint != 0: h.amount += Balance.BOLT_TINT_DAMAGE
			if tint > 0: h.burns = true; h.burn_for = Balance.BOLT_TINT_BURN
			elif tint < 0: h.chill = Balance.BOLT_TINT_CHILL
			target.take_hit(h)
	elif kind == Kind.SHARD:
		if not eaten and not burnt: IceTrace.leave(source as Mage, global_position, trace * left, trace_slows)
		if target and not eaten and not burnt:
			var h := Hit.make({Spells.School.FIRE: Hit.Kind.FIREBALL, Spells.School.ICE: Hit.Kind.ICE, Spells.School.WIND: Hit.Kind.BLADE}.get(school, Hit.Kind.BOLT), damage, source, global_position)
			h.skill = skill; h.chill = chill; h.bind = bind; h.freeze = freeze; h.burns = burns; h.stagger = stagger; h.heavy = heavy; h.full = charge >= Balance.FULL_AT
			if left < 1.0: h.amount *= left; h.chill *= left; h.bind *= left
			h.push = vel.normalized() * push
			target.take_hit(h)
	elif kind == Kind.FIREBALL and not eaten:
		Combat.explode(self, global_position, blast(), Balance.fireball_damage(charge), Hit.Kind.FIREBALL, source, target, lerpf(4.0, 10.0, charge), lerpf(0.18, 0.5, charge), Balance.FIREBALL_SPLASH, Balance.FIREBALL_SPLASH_EDGE, false, "", charge >= Balance.FULL_AT)
	queue_free()
