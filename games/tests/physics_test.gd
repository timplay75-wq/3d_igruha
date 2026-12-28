extends "res://tests/bench.gd"
## Физика стихий: ветер и фаербол по силе, сверло, горящая земля на ветру, пар, волна взрыва и все варианты вкладки «Физика». Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/physics_test.tscn
const K := Projectile.Kind
var booms := []
func near(a: float, b: float, by := 0.05) -> bool: return absf(a - b) < by
func _ready() -> void:
	await open(Kit.FIRE)
	take_hands()
	for part: String in ["balls", "variants", "slashes", "ground", "steam", "shock"]: await call("_" + part)
	Rules.use("new")
	finish()
func there(p) -> bool: return is_instance_valid(p) and not p.dead
## Мой ветер встречает фаербол: [мой жив, шар жив, сколько было взрывов].
func clash(k: Projectile.Kind, charge: float, ball_charge: float, own := false) -> Array:
	await fresh(14.0); booms.clear()
	var ball := Projectile.spawn(h if own else f, K.FIREBALL, ball_charge)
	ball.global_position = Vector3(0, 0.95, 4); ball.vel = Vector3.BACK * 4.0
	ball.burst.connect(func(_a: Vector3, _n: Vector3, _m: Fighter) -> void: if not ball.eaten: booms.append(ball.blast()))
	var p := Projectile.spawn(h, k, charge); p.global_position = Vector3(0, 0.95, 7)
	await wait(0.2)
	return [p, ball]
func _balls() -> void:
	var r := await clash(K.BLADE, 0.0, 1.0); var b: Projectile = r[1]
	check("разрез по полному шару: шар вырос, взрыв %.2f вместо %.2f" % [b.blast(), Balance.fireball_blast(1.0)], not there(r[0]) and there(b) and b.source == f and b.blast() > Balance.fireball_blast(1.0) * 1.1)
	r = await clash(K.BLADE, 0.0, 0.75); b = r[1]; check("по шару 0,75: заряд стал %.2f" % (b.charge if there(b) else 0.0), there(b) and near(b.charge, 0.99, 0.03))
	r = await clash(K.WAVE, 0.0, 0.9); check("волна и почти равный шар: взрыв %s" % [booms], booms.size() == 1 and not there(r[1]))
	r = await clash(K.WAVE, 0.0, 0.2); check("волна задула слабый шар и горит, взрывов %d" % booms.size(), booms.is_empty() and not there(r[1]) and there(r[0]) and r[0].lit)
	r = await clash(K.DRILL, 1.0, 1.0); check("полное сверло прошило полный шар, горит, сила %.2f, шар взорвался за ним" % (r[0].might() if there(r[0]) else 0.0), there(r[0]) and r[0].lit and booms.size() == 1)
	r = await clash(K.DRILL, 0.1, 1.0); check("слабое сверло тоже прошло, а шар полетел дальше слабее", there(r[0]) and there(r[1]) and r[1].charge < 1.0)
	r = await clash(K.BLADE, 0.0, 1.0, true); check("свой шар от своего разреза тоже растёт", there(r[1]) and r[1].boom > 1.1)
func _variants() -> void:
	Rules.pick("wind_ball", 1); var r := await clash(K.BLADE, 0.0, 1.0); check("правило «всегда взрыв»: разрез хлопнул, шар слабее", not there(r[0]) and there(r[1]) and r[1].charge < 0.7); Rules.use("new")
	Rules.pick("wind_ball", 2); r = await clash(K.WAVE, 0.0, 0.2); check("«огонь растёт»: и от сильной волны", there(r[1]) and r[1].charge > 0.6); Rules.use("new")
	Rules.pick("wind_ball", 3); r = await clash(K.WAVE, 0.0, 1.0); check("«ветер съедает»: полного шара нет, взрыва нет", not there(r[1]) and booms.is_empty()); Rules.use("new")
	Rules.pick("wind_ball", 4); r = await clash(K.WAVE, 0.0, 1.0); check("«пролетают»", there(r[0]) and there(r[1]) and r[1].charge == 1.0); Rules.use("new")
	Rules.pick("wind_even", 2); r = await clash(K.BLADE, 0.0, 1.0); check("«взрыв часто»: разрез и полный шар взорвались", booms.size() == 1); Rules.use("new")
	Rules.pick("wind_own", 1); r = await clash(K.BLADE, 0.0, 1.0, true); check("«свой всегда взрыв»", booms.size() == 1); Rules.use("new")
	Rules.pick("wind_own", 2); r = await clash(K.WAVE, 0.0, 0.8, true); check("«свой не замечают»", there(r[0]) and there(r[1]) and r[1].charge == 0.8); Rules.use("new")
	Rules.pick("fan_ball", 1); r = await clash(K.BLADE, 0.0, 1.0); check("«не растёт»", there(r[1]) and r[1].boom == 1.0); Rules.use("new")
	Rules.pick("fan_ball", 2); r = await clash(K.BLADE, 0.0, 1.0); check("«уходит вбок»", there(r[1]) and absf(r[1].vel.x) > 2.0 and r[1].boom > 1.1); Rules.use("new")
	Rules.pick("drill_ball", 1); r = await clash(K.DRILL, 0.1, 1.0); check("«сверло как остальной ветер»: шар его проглотил", not there(r[0]) and there(r[1])); Rules.use("new")
func _slashes() -> void:
	for q: Array in [[0.2, 0], [0.9, 1]]:
		await fresh(12.0); booms.clear(); var ball := Projectile.spawn(f, K.FIREBALL, q[0]); ball.global_position = h.global_position + Vector3(0, 0.95, -2.6); ball.vel = Vector3.BACK * 0.5
		ball.burst.connect(func(_a: Vector3, _n: Vector3, _m: Fighter) -> void: if not ball.eaten: booms.append(1))
		await cast("sweep"); await wait(0.7); check("взмах по шару %.1f: взрывов %d" % [q[0], booms.size()], booms.size() == q[1] and not there(ball))
func burning() -> Array: return Combat.fields(h).filter(func(q: Field) -> bool: return q.burns_for() > 0.0)
func _ground() -> void:
	await fresh(9.0); var z := fire_at(3.5); await wait(0.1); var was := z.time_left(); await cast("gust"); await wait(0.4); var all := burning(); var far := 9.0; var left := 0.0
	for q: Field in all: if q is Burning: far = q.global_position.z; left = q.burns_for()
	check("порыв: огонь переполз на %.1f м, гореть ещё %.1f и %.1f из %.1f" % [3.5 - far, z.time_left(), left, was], all.size() == 2 and 3.5 - far > 1.5 and near(z.time_left(), was - 0.46, 0.1) and near(left, z.time_left(), 0.1))
	await wait(0.4); await cast("gust"); await wait(0.4); check("второй порыв: горящих мест не больше трёх: %d" % burning().size(), burning().size() <= 3)
	await fresh(9.0); z = fire_at(3.5); z.age = z.burn + Balance.PILLAR_DELAY - 0.8; await cast("gust"); await wait(0.25); check("догорающий огонь порыв задул", burning().is_empty())
	await fresh(9.0); z = fire_at(4.0); z.age = z.burn + Balance.PILLAR_DELAY - 0.8; var p := Projectile.spawn(h, K.WAVE, 0.0); await wait(0.2); check("волна задула догорающий и загорелась", burning().is_empty() and there(p) and p.lit)
	for q: Array in [[1, 1, true], [2, 2, false], [3, 0, false]]:
		Rules.pick("ground_fan", q[0]); await fresh(9.0); z = fire_at(3.5); await wait(0.1); hits.clear(); f.global_position = Vector3(0, 0, -0.5); await cast("gust"); await wait(0.25); check("порыв по земле, вариант %d: горящих мест %d, волна %s" % [q[0], burning().size(), got(Hit.Kind.GUST) + got(Hit.Kind.FLAME) >= Balance.FAN_WAVE], burning().size() == q[1] and (got(Hit.Kind.GUST) >= Balance.FAN_WAVE) == q[2]); Rules.use("new")
	var time: Array[float] = []
	for i in 2:
		Rules.pick("fire_ice", i); await fresh(12.0); IceTrace.leave(h, Vector3(3, 0, 3), 0.8, true, 9.0); var w := IceWall.raise(h, "ice_wall", Vector3(3, 0, 3)); z = FirePillar.spawn(h, Vector3(3, 0, 3)); z.age = Balance.PILLAR_DELAY; await wait(1.0); time.append(z.time_left()); Rules.use("new")
	check("огонь на льду догорает быстрее: %.1f против %.1f" % time, time[0] < time[1] - 0.3)
func clouds() -> Array: return Combat.fields(h).filter(func(q: Field) -> bool: return q is Steam)
func ice(might: float) -> Projectile:
	return Projectile.shard(h, "", {vel = Vector3.FORWARD * 20.0, radius = 0.2, life = 2.0, damage = 9.0, chill = 0.3, school = Spells.School.ICE, force = might})
func _steam() -> void:
	await fresh(12.0); fire_at(4.0); ice(0.9); await wait(0.45); var c := clouds(); check("лёд сквозь огонь: облако пара %d" % c.size(), c.size() == 1)
	if c.is_empty(): return
	check("между магами оно мешает: %.1f, в стороне нет: %.1f" % [Steam.on_way(h, h.global_position, f.global_position), Steam.on_way(h, Vector3(9, 0, 9), Vector3(9, 0, -9))], Steam.on_way(h, h.global_position, f.global_position) == 1.0 and Steam.on_way(h, Vector3(9, 0, 9), Vector3(9, 0, -9)) == 0.0)
	Projectile.spawn(h, K.BLADE, 0.0); await wait(0.75); check("разрез его разогнал", clouds().is_empty())
	await fresh(12.0); Steam.puff(h, Vector3.ZERO, 0.6); Steam.puff(h, Vector3(0.4, 0, 0), 0.6); check("рядом одно облако, а не два", clouds().size() == 1); await wait(Balance.STEAM + 0.2); check("и само тает", clouds().is_empty())
	Rules.pick("steam", 2); await fresh(12.0); fire_at(4.0); ice(0.9); await wait(0.4); check("«только картинка»", clouds().is_empty()); Rules.use("new")
func _shock() -> void:
	for i in 3:
		Rules.pick("shock", i); await fresh(18.0)
		var at := Vector3(0, 0.95, 4); var bolt := Projectile.spawn(f, K.BOLT, 0.0); bolt.global_position = at + Vector3(2, 0, 0); bolt.vel = Vector3.RIGHT * 0.1
		var big := Projectile.spawn(f, K.WAVE, 0.0); big.global_position = at + Vector3(-2, 0, 0); big.vel = Vector3.LEFT * 0.1
		var small := FirePillar.spawn(h, Vector3(0, 0, 7.6)); small.radius = 1.0; small.fired = true; small.age = small.burn + Balance.PILLAR_DELAY - 1.8
		var v := Vortex.spawn(f, Vector3.FORWARD); v.global_position = Vector3(3.2, 0, 4); v.vel = Vector3.LEFT * 3.2
		Combat.explode(h, at, 3.0, 70.0, Hit.Kind.FIREBALL, h, null, 5.0, 0.0)
		check("волна, вариант %d: снаряд цел %s, волна ветра цела %s, мелкий огонь горит %s, вихрь к взрыву %s" % [i, there(bolt), there(big), small.burning(), v.vel.x < 0.0], there(bolt) == (i == 2) and there(big) and small.burning() == (i > 0) and (v.vel.x < 0.0) == (i > 0))
		Rules.use("new")
	await fresh(18.0); var weak := Projectile.spawn(f, K.BOLT, 0.0); weak.global_position = Vector3(1, 0.95, 4); Combat.explode(h, Vector3(0, 0.95, 4), 3.0, 20.0, Hit.Kind.FIREBALL, h, null, 5.0, 0.0); check("слабый взрыв никого не сносит", there(weak))
