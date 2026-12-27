extends "res://tests/bench.gd"
## Стихии друг против друга: чужие снаряды в воздухе, огонь и лёд по силе, пробитие щита. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/clash_test.tscn [-- only=shots,shield]
const K := Projectile.Kind
var only: PackedStringArray = []
func near(a: float, b: float, by := 0.05) -> bool: return absf(a - b) < by
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("only="): only = s.trim_prefix("only=").split(",")
	await open(Kit.FIRE)
	take_hands()
	for part: String in ["shots", "ring", "shield"]:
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
