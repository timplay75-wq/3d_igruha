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
	for part: String in ["shots", "ring", "shield", "modes", "traces"]:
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
	await fresh(14.0); ball = Projectile.spawn(h, K.FIREBALL, 1.0); r = await meet(ball, Projectile.spawn(f, K.FIREBALL, 0.4))
	check("сильный фаербол ломает слабый и летит дальше: %.2f" % ball.charge, r == [ball, null] and near(ball.charge, 0.5))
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
