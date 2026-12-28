extends "res://tests/bench.gd"
## Стихии друг против друга: чужие снаряды в воздухе, огонь и лёд по силе, пробитие щита, следы и раскол. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/clash_test.tscn [-- only=shots,shield]
const K := Projectile.Kind
var only: PackedStringArray = []
func near(a: float, b: float, by := 0.05) -> bool: return absf(a - b) < by
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("only="): only = s.trim_prefix("only=").split(",")
	await open(Kit.FIRE)
	take_hands()
	for part: String in ["shots", "ring", "shield", "modes", "traces", "gale", "walls", "streams", "vortexes", "rush", "deep", "both", "spared", "own"]:
		if only.is_empty() or part in only: await call("_" + part)
	Rules.use("new")
	finish()
func alive() -> Array: return get_tree().get_nodes_in_group("projectiles")
## Мой и чужой снаряды летят навстречу. Что осталось через миг после встречи: [мой, чужой], null: пропал.
func meet(mine: Projectile, its: Projectile, s := 0.45) -> Array:
	await wait(s)
	return [mine if is_instance_valid(mine) and not mine.dead else null, its if is_instance_valid(its) and not its.dead else null]
func ice(who: Mage, might: float, way: Vector3) -> Projectile:
	return Projectile.shard(who, "", {vel = way * 20.0, radius = 0.2, life = 2.0, damage = 9.0, chill = 0.3, school = Spells.School.ICE, force = might})
# ------------------------------------------------------------ снаряды в воздухе
func _shots() -> void:
	var fwd := Vector3(0, 0, -1)
	await fresh(14.0); var r := await meet(Projectile.spawn(h, K.BOLT, 0.0), Projectile.spawn(f, K.BOLT, 0.0))
	check("мана-снаряды встретились: пропали оба, никого не задели", r == [null, null] and hits.is_empty() and own == 0.0)
	await fresh(14.0); var ball := Projectile.spawn(h, K.FIREBALL, 1.0); var was := ball.radius; r = await meet(ball, Projectile.spawn(f, K.BOLT, 0.0))
	check("фаербол сбил мана-снаряд и ослаб до %.2f, стал мельче" % ball.charge, r == [ball, null] and near(ball.charge, 0.8) and ball.radius < was)
	await fresh(14.0); ball = Projectile.spawn(h, K.FIREBALL, 0.05); r = await meet(ball, Projectile.spawn(f, K.BOLT, 0.0))
	check("еле заряженный фаербол гаснет о мана-снаряд", r[0] == null and hits.is_empty())
	await fresh(14.0); ball = Projectile.spawn(h, K.FIREBALL, 1.0); var far := [0.0, 0]; var other := Projectile.spawn(f, K.FIREBALL, 0.4)
	# общий взрыв делает тот, кто заметил встречу первым, а второй пропадает без взрыва
	for q: Projectile in [ball, other]: q.burst.connect(func(_a: Vector3, _n: Vector3, _m: Fighter) -> void: if not q.eaten: far[0] = q.blast(); far[1] += 1)
	r = await meet(ball, other)
	check("два фаербола взорвались вместе, взрыв %.1f м вместо %.1f" % [far[0], Balance.fireball_blast(1.0)], r == [null, null] and far[1] == 1 and far[0] > Balance.fireball_blast(1.0) * 1.3)
	await fresh(14.0); r = await meet(Projectile.spawn(h, K.FIREBALL, 0.6), Projectile.spawn(f, K.FIREBALL, 0.6)); check("равные взорвались оба", r == [null, null])
	await fresh(14.0); var spike := ice(h, 0.3, fwd); r = await meet(spike, Projectile.spawn(f, K.BOLT, 0.0)); check("сосулька сильнее мана-снаряда, но осталась от неё треть: %.2f" % spike.left, r == [spike, null] and near(spike.left, 0.33))
	await wait(0.5); check("и бьёт слабее: %.1f" % got(Hit.Kind.ICE), near(got(Hit.Kind.ICE), 3.0, 0.3))
	await fresh(14.0); ball = Projectile.spawn(f, K.FIREBALL, 1.0); r = await meet(ice(h, 0.3, fwd), ball); check("сосулька ослабила фаербол: %.2f" % ball.charge, r == [null, ball] and near(ball.charge, 0.7))
	await fresh(14.0); r = await meet(Projectile.spawn(h, K.BOLT, 0.0), Projectile.spawn(h, K.BOLT, 0.0), 0.2); check("свои рядом летят спокойно", r[0] != null and r[1] != null)
	Rules.pick("shots_meet", 1); await fresh(14.0); r = await meet(Projectile.spawn(h, K.BOLT, 0.0), Projectile.spawn(f, K.BOLT, 0.0), 0.4); check("правило «пролетают»", r[0] != null and r[1] != null); Rules.use("new")
func _ring() -> void:
	for q: Array in [["мана-снаряд", K.BOLT], ["фаербол", K.FIREBALL]]:
		await fresh(9.0); act = "fire_ring"; await wait(0.42); act = ""; var p := Projectile.spawn(f, q[1], 0.5); await wait(0.3); var there := is_instance_valid(p) and not p.dead
		check("огненное кольцо и %s: %s" % [q[0], "пролетел" if there or own > 0.0 else "сгорел"], (there or own > 0.0) == (q[1] == K.FIREBALL)); await wait(0.6)
# ------------------------------------------------------------ щит
func _shield() -> void:
	for q: Array in [["shackles", 1.35, 6.0], ["sweep", 0.06, 3.0], ["rift", 0.06, 5.0], ["fire_ring", 0.06, 3.0], ["phoenix", 0.06, 4.0]]:
		await fresh(q[2]); f.shield = true; f.mana = 100.0; await cast(q[0], q[1]); await wait(0.9)
		check("%s ломает щит, ноги свободны" % q[0], not f.shield and f.bound_left == 0.0)
	Rules.pick("shield_more", 1); await fresh(3.0); f.shield = true; await cast("sweep"); await wait(0.7); check("правило «как было»: взмах щит не ломает", f.shield); Rules.use("new")
	for m: Mage.Mode in [Mage.Mode.NONE, Mage.Mode.FIRE]:
		await fresh(2.5); f.shield = true; h.set_mode(m); act = "hurricane"; await wait(1.3); var held := f.shield; act = ""; await wait(0.15)
		check("ураган, режим %d: крутит, щит %s; бросок, щит %s" % [m, "цел" if held else "сломан", "цел" if f.shield else "сломан"], held and f.shield == (m == Mage.Mode.NONE)); h.set_mode(Mage.Mode.NONE)
	await fresh(9.0); h.global_position = Vector3(-1.0, 0, -3.9); f.global_position = Vector3(-1.0, 0, 8.0); turn = Vector3(-10.0, 0, -11.9); await wait(0.2)
	await cast("shackles", 1.35); await wait(0.12); var n := 0
	for i in 30: n = maxi(n, alive().size()); await wait(0.01)
	turn = Vector3.ZERO; check("полные оковы разбились о колонну: осколков %d" % n, n == Balance.SHACKLES_SHARDS)
# ------------------------------------------------------------ режимы и холод вокруг
const FI := Spells.School.FIRE
const IC := Spells.School.ICE
func _modes() -> void:
	await fresh(8.0); h.set_mode(Mage.Mode.ICE); var one := [h.power(IC), h.pace(IC), h.thrift(IC), h.power(FI), h.pace(FI), h.thrift(FI)]
	h.mana = 100.0; await cast("chill"); await wait(0.1); var two := [h.power(IC), h.pace(IC), h.thrift(IC), h.power(FI), h.pace(FI), h.thrift(FI)]
	check("ледяной режим: лёд %.2f, быстрее в %.2f, цена %.2f; огонь %.2f, %.2f, %.2f" % one, one[0] > 1.0 and one[1] > 1.0 and one[2] < 1.0 and one[3] < 0.7 and one[4] < 1.0 and one[5] > 1.0)
	check("с холодом вокруг: %.2f, %.2f, %.2f; огонь %.2f, %.2f, %.2f" % two, h.deep() and two[0] > one[0] and two[1] > one[1] and two[2] < one[2] and two[3] < one[3] and two[4] < one[4] and two[5] > one[5])
	h.set_mode(Mage.Mode.NONE); check("один холод слабее одного режима: %.2f" % h.power(IC), h.power(IC) > 1.0 and h.power(IC) < one[0] and not h.deep()); h.set_mode(Mage.Mode.ICE)
	for q: Array in [[Mage.Mode.NONE, 1.1, 50.0], [Mage.Mode.FIRE, 0.88, 40.0], [Mage.Mode.ICE, 1.57, 65.0]]:
		await fresh(12.0); h.set_mode(q[0]); h.mana = 100.0; var s := h.clock; act = "fireball"; while h.charge < 1.0 and h.clock - s < 3.0: await get_tree().physics_frame
		var took := h.clock - s; var paid := 100.0 - h.mana + took * Balance.MANA_REGEN; act = ""; h.set_mode(Mage.Mode.NONE)
		check("фаербол, режим %d: полный за %.2f с, маны %.0f" % [q[0], took, paid], near(took, q[1], 0.06) and near(paid, q[2], 3.0))
	for q: Array in [[Mage.Mode.FIRE, true, 0.0], [Mage.Mode.ICE, false, Balance.BOLT_TINT_CHILL * Balance.MODE_STRONG]]:
		await fresh(6.0); h.set_mode(q[0]); await cast("bolt"); await wait(0.45)
		check("мана-снаряд в режиме %d: %.1f урона, горит %s, холода %.2f" % [q[0], got(Hit.Kind.BOLT), f.burn_left > 0.0, f.chill], near(got(Hit.Kind.BOLT), 10.5, 0.01) and (f.burn_left > 0.0) == q[1] and near(f.chill, q[2], 0.02)); h.set_mode(Mage.Mode.NONE)
	await fresh(9.0); h.set_mode(Mage.Mode.FIRE); await cast("phoenix"); await wait(0.6); check("жар феникса в режиме летит так же далеко: %.1f м" % (7.0 - h.global_position.z), near(7.0 - h.global_position.z, Balance.PHOENIX_FAR, 1.2)); h.set_mode(Mage.Mode.NONE)
# ------------------------------------------------------------ следы и раскол
func traces() -> Array: return Combat.fields(h).filter(func(q: Field) -> bool: return q is IceTrace)
## Раскол и всё, что он взорвал. Возвращает, сколько обещал worth прямо перед кастом.
func quake() -> float: var k := Shatter.worth(h, f); await cast("shatter"); await wait(Balance.SHATTER_WINDUP + 0.5); return k
func _traces() -> void:
	var B := Balance
	await fresh(6.0); await cast("icicle", 0.2); await wait(0.4); var q := traces()
	check("сосулька оставила след у ног врага: %d, холодным не считается" % q.size(), q.size() == 1 and Field.flat(q[0].global_position - f.global_position).length() < 1.0 and not q[0].cold())
	f.chill = 0.0; hits.clear(); var k := await quake(); check("раскол его взорвал: обещал %.1f, нанёс %.1f" % [k, got(Hit.Kind.ICE)], traces().is_empty() and k > 5.0 and near(k, got(Hit.Kind.ICE), 0.5))
	await fresh(6.0); for i in 4: IceTrace.leave(h, f.global_position + Vector3(1.3 * cos(i * TAU / 4), 0, 1.3 * sin(i * TAU / 4)), 0.45)
	var four := traces().size(); k = await quake(); check("четыре следа вокруг: %d, обещал %.1f, нанёс %.1f, хозяин цел" % [four, k, got(Hit.Kind.ICE)], four == 4 and near(k, got(Hit.Kind.ICE), 1.0) and k < 8.0 * 2.5 and own == 0.0)
	await fresh(6.0); f.chill = 0.5; k = Shatter.worth(h, f); check("озябший без следов: обещает %.1f и ничего не тронул" % k, near(k, B.SHATTER_COLD.x + 0.5 * B.SHATTER_COLD.y, 0.1) and f.chill == 0.5)
	await fresh(6.0); IceTrace.leave(h, Vector3(3, 0, 0), 0.4); IceTrace.leave(h, Vector3(3.3, 0, 0), 0.4); q = traces(); check("два рядом срослись: %d, радиус %.2f" % [q.size(), q[0].radius], q.size() == 1 and q[0].radius > 0.45 and q[0].radius < 0.6)
	for i in 30: IceTrace.leave(h, Vector3(-6 + (i % 6) * 2.0, 0, -6 + (i / 6) * 2.0), 0.3)
	check("следов не больше %d" % B.TRACES, traces().size() == B.TRACES)
	await fresh(6.0); IceTrace.leave(h, Vector3(3, 0, 0), 0.4); Combat.heat(h, Vector3(3, 0, 0), Vector3(3, 0, 0), 1.0, 1.0, h); check("огонь след растопил", traces().is_empty())
	IceTrace.leave(h, Vector3(3, 0, 0), 0.4, false, 0.4); await wait(0.5); check("и сам пропадает", traces().is_empty())
	await fresh(6.0); h.mana = 100.0; f.shield = true; var w := IceWall.raise(h, "ice_wall", f.global_position + Vector3(0, 0, 1.0)); await wait(0.3); k = await quake()
	check("стена взорвалась вплотную и сломала щит, урон %.1f (обещал %.1f)" % [got(Hit.Kind.ICE), k], w.over and not f.shield)
	for deep: bool in [false, true]:
		await fresh(6.0); h.mana = 100.0; f.shield = true
		if deep: h.set_mode(Mage.Mode.ICE); await cast("chill"); await wait(0.1)
		await cast("icicle", 0.2); await wait(0.35); check("сосулька, двойной лёд %s: щит %s" % [deep, "цел" if f.shield else "сломан"], f.shield != deep)
	h.mana = 100.0; await cast("ice_wall", 0.45); await wait(0.3); check("и у стены наледь: %d" % traces().filter(func(t: IceTrace) -> bool: return t.kept).size(), traces().any(func(t: IceTrace) -> bool: return t.kept and t.cold()))
	h.set_mode(Mage.Mode.NONE); await fresh(6.0); Rules.pick("ice_traces", 1); await cast("icicle", 0.2); await wait(0.4); check("правило «следов нет»", traces().is_empty()); Rules.use("new")
# ------------------------------------------------------------ ветер и огонь по силе
func cut(who: Mage, k: Projectile.Kind, c := 1.0, look := 0) -> Projectile:
	var p := Projectile.spawn(who, k, c); p.lit = look > 0; p.iced = look < 0; return p
func _gale() -> void:
	# мой разрез или волна против его фаербола: [что, заряд, вид, фаербол, жив ли мой, горит ли, жив ли его]
	for q: Array in [["волна и слабый шар", K.WAVE, 0, 0.3, true, true, false], ["разрез и полный шар", K.BLADE, 0, 1.0, false, false, true], ["горящая волна и шар", K.WAVE, 1, 0.8, true, true, true], ["ледяная волна и шар", K.WAVE, -1, 0.6, true, false, false]]:
		await fresh(7.5); var ball := Projectile.spawn(f, K.FIREBALL, q[3]); ball.vel *= 0.5; var p := cut(h, q[1], 1.0, q[2]); var booms := [0]; ball.burst.connect(func(_a: Vector3, _n: Vector3, _m: Fighter) -> void: booms[0] += 1)
		var r := await meet(p, ball, 0.2); check("%s: мой %s, горит %s, сила %.2f; шар %s" % [q[0], "летит" if r[0] else "пропал", r[0] != null and p.lit, p.power if r[0] else 0.0, "летит" if r[1] else "взорвался"], (r[0] != null) == q[4] and (r[0] == null or p.lit == q[5] and p.power < 1.0) and (r[1] != null) == q[6])
	# зона: ветер сквозь неё летит целым
	await fresh(9.0); var z := fire_at(4.0); var left := z.time_left(); var w := cut(h, K.WAVE); await wait(0.2); check("волна над горящей землёй: сила %.2f, горит %s, земля почти та же: %.1f с" % [w.power, w.lit, z.time_left()], w.power == 1.0 and w.lit and z.time_left() > (left - 0.2) * 0.6)
	# сосулька сквозь огонь
	for q: Array in [[0.3, false], [1.0, true]]:
		await fresh(14.0); z = fire_at(5.0); var s := ice(h, q[0], Vector3(0, 0, -1)); await wait(0.42); var on := is_instance_valid(s) and not s.dead; check("осколок силой %.1f сквозь столб огня: %s" % [q[0], "прошёл, осталось %.2f" % s.left if on else "растаял"], on == q[1] and (not on or s.left < 0.8))
	# мороз по земле под фаерболом
	await fresh(12.0); await cast("frost", 0.35); var low := Projectile.spawn(f, K.FIREBALL, 0.8); await wait(0.6); check("ледяная волна по земле ослабила фаербол: %.2f" % (low.charge if is_instance_valid(low) else 0.0), not is_instance_valid(low) or low.dead or low.charge < 0.6)
# ------------------------------------------------------------ ветер по ледяной стене
func _walls() -> void:
	for q: Array in [["sweep", 0.06, 0.6, 2.2], ["rift", 0.06, 1.0, 5.0], ["wind_step", 0.06, 0.8, 5.0], ["hurricane", 1.7, 0.4, 2.8], ["wave", 0.06, 1.0, 5.0], ["drill", 1.72, 0.6, 6.0]]:
		var lost: Array[float] = []
		for m: Mage.Mode in [Mage.Mode.NONE, Mage.Mode.FIRE]:
			await fresh(9.0); h.set_mode(m); h.mana = 100.0; h.endless_mana = true; f.global_position = h.global_position + Vector3(0, 0, -q[3])
			var w := IceWall.raise(f, "ice_wall", h.global_position + Vector3(0, 0, -q[3])); f.global_position.z -= 3.0; turn = w.global_position - f.global_position; await wait(0.45); var was := w.hp; await cast(q[0], q[1]); await wait(q[2])
			lost.append(was - w.hp if is_instance_valid(w) and not w.over else was); h.set_mode(Mage.Mode.NONE); h.endless_mana = false; turn = Vector3.ZERO
		check("%s по стене: обычный снял %.0f, огненный %.0f из %.0f" % [q[0], lost[0], lost[1], Balance.WALL_HP], lost[0] > 3.0 and lost[1] > lost[0] * 1.3 and lost[1] < Balance.WALL_HP)
# ------------------------------------------------------------ струи
func _streams() -> void:
	var foe := ["flame"]; var drive := func(it: Intent) -> void:
		it.aim = h.chest(); it.ground = h.global_position
		if foe[0] != "": it.set(foe[0], true)
	await fresh(3.6); var b := Hands.new(); b.does = drive; f.set_brain(b); f.endless_mana = true; await wait(0.7); var burnt := own; own = 0.0; await cast("gust"); await wait(0.45)
	check("порыв в огнемёт: мне за 0,5 с %.1f (было %.1f за 0,7), огонь вернулся в него: %s" % [own, burnt, hits], f._choked > 0.1 and got(Hit.Kind.GUST) + got(Hit.Kind.FLAME) > 5.0 and got(Hit.Kind.GUST) + got(Hit.Kind.FLAME) < 20.0)
	for q: Array in [["ice_beam", 6.0], ["ice_breath", 4.5]]:
		await fresh(q[1]); await wait(0.5); h.endless_mana = true; own = 0.0; act = q[0]; await wait(1.0); var there: float = f._met_at; act = ""; check("%s против огнемёта: сошлись в %.1f м от него, мне %.1f" % [q[0], there, own], there > 0.5 and there < f.flame_range() and own < 8.0); await wait(0.3)
	foe[0] = "ice_beam"; await fresh(6.0); await wait(1.0); var there2 := f.casting is IceBeam; turn = Vector3(0, 0, 2.5); await cast("rift"); await wait(Balance.RIFT_DELAY + 0.45); check("рассечение оборвало луч: был %s" % there2, there2 and not (f.casting is IceBeam)); foe[0] = ""; turn = Vector3.ZERO
	f.endless_mana = false; h.endless_mana = false; f.set_brain(Brain.new())
	# дыра в кольце
	await fresh(9.0); await cast("fire_ring", 0.06); await wait(0.45); var ring: RingWave = null
	for n in Combat.fields(self): if n is RingWave: ring = n as RingWave
	if ring: ring.pierce(ring.global_position + Vector3(0, 0, -2), 0.6)
	check("лёд пробил дыру в кольце: туда огня нет, вбок есть", ring != null and ring.holed(ring.global_position + Vector3(0, 0, -3)) and not ring.holed(ring.global_position + Vector3(3, 0, 0))); await wait(0.8)
	# рассечение режет наледь
	await fresh(9.0); await cast("frost", 0.35); await wait(0.8); var strip: FrostStrip = null
	for n in Combat.fields(self): if n is FrostStrip: strip = n as FrostStrip
	turn = Vector3(0, 0, 3.0); await cast("rift"); await wait(Balance.RIFT_DELAY + 0.3); turn = Vector3.ZERO; check("рассечение прорезало наледь", strip != null and strip.slits.size() == 1)
	# огненный ураган над чужим лучом стынет
	await fresh(5.0); h.set_mode(Mage.Mode.FIRE); h.endless_mana = true; act = "hurricane"; await wait(1.2); var s: WindStorm = null
	for n in Combat.fields(self): if n is WindStorm: s = n as WindStorm
	var hot := s.heat; foe[0] = "ice_beam"; b = Hands.new(); b.does = drive; f.set_brain(b); f.endless_mana = true; await wait(1.0); var mid := s.heat; await wait(1.6); check("луч по огненному урагану: жар %.2f, потом %.2f, потом лёд %.2f" % [hot, mid, s.frost], hot > 0.5 and mid < hot * 0.7 and s.heat < 0.2 and s.frost > 0.1)
	act = ""; h.set_mode(Mage.Mode.NONE); h.endless_mana = false; f.endless_mana = false; f.set_brain(Brain.new()); await wait(0.3)
# ------------------------------------------------------------ вихри
func _vortexes() -> void:
	await fresh(14.0); var a := Vortex.spawn(h, Vector3.RIGHT); var c := Vortex.spawn(f, Vector3.RIGHT); a.global_position = Vector3(0, 0, 4); c.global_position = Vector3(1.5, 0, 4); a.vel = Vector3.ZERO; c.vel = Vector3.ZERO; a.life = 6.0; c.life = 3.0
	var r0 := a.radius(); var one := a.time_left(); await wait(0.5); check("два вихря слились в мой: радиус %.2f вместо %.2f, жить %.1f с вместо %.1f" % [a.radius(), r0, a.time_left(), one - 0.5], not a.over and c.over and a.source == h and a.mass == 2.0 and a.radius() > r0 * 1.25 and a.time_left() > one - 0.5)
	await fresh(14.0); a = Vortex.spawn(h, Vector3.RIGHT); c = Vortex.spawn(f, Vector3.RIGHT); a.global_position = Vector3(0, 0, 4); c.global_position = Vector3(1.5, 0, 4); a.vel = Vector3.ZERO; c.vel = Vector3.ZERO; a.life = 2.0; await wait(0.5); check("а вражеский, которому дольше жить, забирает мой", a.over and not c.over and c.source == f)
	var far: Array[float] = []
	for q: float in [0.5, 1.0]:
		await fresh(14.0); a = Vortex.spawn(h, Vector3.RIGHT); a.global_position = Vector3(0, 0, 4); a.vel = Vector3.ZERO; await wait(0.3); a.arm(h, q); far.append(a.boom_radius()); far.append(a.boom_damage())
	check("взрыв вихря по силе шара: %.1f м на %.0f и %.1f м на %.0f" % far, far[0] < far[2] * 0.85 and far[1] < far[3] * 0.65)
	Rules.pick("vx_merge", 1); await fresh(14.0); a = Vortex.spawn(h, Vector3.RIGHT); c = Vortex.spawn(f, Vector3.RIGHT); a.global_position = Vector3(0, 0, 4); c.global_position = Vector3(1.0, 0, 4); await wait(0.5); check("правило «проходят насквозь»", not a.over and not c.over); Rules.use("new")
# ------------------------------------------------------------ чистый ветер и разгон
func _rush() -> void:
	await fresh(5.0); h.mana = 100.0; var seen: Array[int] = []; var note := func(n: int) -> void: seen.append(n)
	h.rushed.connect(note); for i in 3: await cast("blade"); await wait(0.72)
	await wait(0.25); check("три разреза подряд попали: разгон %d, бег %.2f, каст %.2f" % [h.rush, h.move_mult(), h.pace(Spells.School.WIND)], h.rush == 3 and h.move_mult() > 1.1 and near(h.pace(Spells.School.WIND), Balance.GALE_PURE * 1.18, 0.01))
	turn = Vector3(40, 0, 0); await wait(0.2); await cast("blade"); await wait(1.6); turn = Vector3.ZERO; check("промах сбил: %s" % [seen], h.rush == 0 and str(seen) == "[1, 2, 3, 0]")
	h.mana = 100.0; await cast("blade"); await wait(0.6); h.set_mode(Mage.Mode.FIRE); check("в режиме разгона нет", h.rush == 0); h.mana = 100.0; await cast("blade"); await wait(0.6); check("  и не копится", h.rush == 0)
	var cost := [h.skill_cost(Mage.Skill.RIFT), h.skill_cost(Mage.Skill.BLADE)]; h.set_mode(Mage.Mode.NONE); check("рассечение %.0f маны, в режиме %.0f; разрез %.0f и %.0f" % [h.skill_cost(Mage.Skill.RIFT), cost[0], h.skill_cost(Mage.Skill.BLADE), cost[1]], cost[0] > h.skill_cost(Mage.Skill.RIFT) * 1.15 and cost[1] < h.skill_cost(Mage.Skill.BLADE) * 1.2)
	await fresh(5.0); h.mana = 100.0; await cast("blade"); await wait(0.6); var had := h.rush; await wait(Balance.RUSH_LASTS); check("без ветра разгон остывает: %d, потом %d" % [had, h.rush], had == 1 and h.rush == 0); h.rushed.disconnect(note)
# ------------------------------------------------------------ двойной лёд и ветер
func _deep() -> void:
	var out: Array[Array] = []
	for deep: bool in [false, true]:
		await fresh(9.0); h.mana = 100.0; h.set_mode(Mage.Mode.ICE)
		if deep: await cast("chill"); await wait(0.1)
		h.mana = 100.0; var s := h.clock; var p := cut(h, K.DRILL, 1.0, -1); var speed := p.vel.length(); while got(Hit.Kind.BLADE) == 0.0 and h.clock - s < 1.5: await get_tree().physics_frame
		out.append([speed, got(Hit.Kind.BLADE), traces().size()]); h.set_mode(Mage.Mode.NONE); await wait(0.2)
	check("сверло: скорость, урон, следы %s; при двойном льде %s" % out, out[1][0] < out[0][0] * 0.8 and out[1][1] > out[0][1] * 1.2 and out[0][2] == 0 and out[1][2] >= 3)
	await fresh(3.0); h.set_mode(Mage.Mode.ICE); await cast("chill"); h.mana = 100.0; await cast("sweep"); await wait(0.5); check("взмах при двойном льде оставил следы: %d" % traces().size(), traces().size() >= 2); h.set_mode(Mage.Mode.NONE)
# ------------------------------------------------------------ двойной лёд: своя прибавка, больше и суммы, и произведения
func _both() -> void:
	var out: Array[Array] = []
	for deep: bool in [false, true]:
		await fresh(9.0); h.mana = 100.0; h.set_mode(Mage.Mode.ICE)
		if deep: await cast("chill"); await wait(0.1)
		h.endless_mana = true; f.endless_hp = true; act = "ice_beam"; await wait(0.8); var beam: float = (h.casting as IceBeam).reach(); act = ""; await wait(0.3)
		var ice_ := FrostStrip.run(h, "frost"); var spikes := IceSpikes.grow(h, "ice_spikes", Vector3(6, 0, 0))
		var row := [h.power(IC), beam, ice_.full, ice_.life, spikes.radius]
		await wait(0.4); f.reset(f.global_position, h.global_position); var cold := Hit.make(Hit.Kind.ICE, 1.0, h, f.chest()); cold.chill = 1.0; f.take_hit(cold); row.append(f.frozen_left); row.append(1.0 / f._rest_from_ice)
		out.append(row); h.endless_mana = false; f.endless_hp = false; h.set_mode(Mage.Mode.NONE)
	check("сила, луч, наледь, сколько лежит, клыки, заморозка, как скоро снова: %s; вместе с холодом %s" % out, range(7).all(func(i: int) -> bool: return out[1][i] >= out[0][i] * 1.35))
	var one := Balance.MODE_WIDE * Balance.AURA_WIDE; check("больше, чем просто перемножить: %.2f и %.2f" % [Balance.DEEP_WIDE, one], Balance.DEEP_WIDE > one and Balance.DEEP_STRONG > Balance.MODE_STRONG * Balance.AURA_STRONG)
# ------------------------------------------------------------ холод и сам ледяной маг
func _spared() -> void:
	var sting := func(who: Mage, k: float) -> void: var c := Hit.make(Hit.Kind.ICE, 0.1, who, h.chest()); c.chill = k; c.breaks_cast = false; h.take_hit(c)
	var stand := func() -> float: var s := FrostStrip.run(h, "frost"); s.done = s.long; s.global_position = h.global_position - s.way * 2.0; await wait(1.0); return h.chill
	for q: Array in [["без режима", false, false], ["ледяной режим", true, false], ["один холод вокруг", false, true], ["оба", true, true]]:
		await fresh(9.0); h.mana = 100.0; h.endless_mana = true
		if q[1]: h.set_mode(Mage.Mode.ICE)
		if q[2]: await cast("chill"); await wait(0.1)
		var feet: float = await stand.call(); h.chill = 0.0
		for i in 6: sting.call(h, 0.5)
		var froze := h.frozen(); var mine := h.chill; h.chill = 0.0; h.frozen_left = 0.0; sting.call(f, 0.5); var its := h.chill
		var spared: bool = q[1] or q[2]
		check("%s: на своей наледи %.2f, от своего льда %.2f, замёрз %s, от чужого %.2f из 0.50" % [q[0], feet, mine, froze, its], froze != spared and (its < 0.5) == spared and (feet == 0.0 and mine == 0.0 and its <= 0.21 if q[1] and q[2] else mine > 0.3 and feet > 0.1))
		h.endless_mana = false; h.set_mode(Mage.Mode.NONE)
	Rules.pick("ice_spares", 1); await fresh(9.0); h.set_mode(Mage.Mode.ICE); sting.call(h, 1.0); check("правило «морозит, как всех»", h.frozen()); h.set_mode(Mage.Mode.NONE); Rules.use("new")
# ------------------------------------------------------------ особенность одного снаряда: строка в own, остальное по общим правилам
func _own() -> void:
	var left: Array[float] = []
	for q: Dictionary in [{}, {tough = 4.0}]:
		await fresh(14.0); var p := cut(h, K.BLADE); p.own = q; p.vel = Vector3.FORWARD * 14.0; p.life = 2.0; await meet(p, Projectile.spawn(f, K.BOLT, 0.0)); left.append(p.might() if is_instance_valid(p) and not p.dead else 0.0)
	check("обычный разрез после мана-снаряда %.2f, крепкий %.2f" % left, near(left[0], 0.2) and near(left[1], 0.35))
	await fresh(14.0); var v := Vortex.spawn(f, Vector3.BACK); v.global_position = Vector3(0, 0, 8); v.vel = Vector3.BACK * 0.01; v.frost = 0.6; var s := cut(h, K.BLADE); s.own = {steady = true}; s.vel = Vector3.FORWARD * 14.0; s.life = 2.0; await wait(0.4)
	check("стойкий разрез вихрь не сбил, а стихию он берёт как все: %.1f°, лёд %s" % [rad_to_deg(s.vel.angle_to(Vector3.FORWARD)), s.iced], s.vel.angle_to(Vector3.FORWARD) < 0.01 and s.iced)
