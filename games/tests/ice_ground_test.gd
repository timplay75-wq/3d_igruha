extends "res://tests/bench.gd"
## Лёд на земле: стена, наледь, холод вокруг мага. Одну часть отдельно: -- only=wall
## godot --headless --fixed-fps 120 --path . res://tests/ice_ground_test.tscn
const S := Spells.School
var only := ""
func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func aim(p: Vector3) -> void: turn = p - f.global_position
func walls() -> Array[Field]: return Combat.fields(self).filter(func(q: Field) -> bool: return q is IceWall)
## Стена хозяина who сразу стоит целиком.
func put(at: Vector3, who: Mage = h) -> IceWall:
	var w := IceWall.raise(who, "ice_wall", at); await wait(Balance.WALL_GROW + 0.05); return w
func shoot(kind: Projectile.Kind, charge := 0.0, who: Mage = h) -> Projectile: return Projectile.spawn(who, kind, charge)
## Враг sec секунд идёт в сторону dir, рывок по желанию.
func march(m: Mage, dir: Vector2, sec: float, dash := false) -> void:
	var b := Hands.new(); b.does = func(it: Intent) -> void: it.aim = m.global_position + Vector3(dir.x, 0, dir.y) * 5.0; it.move = dir; it.dash = dash
	m.set_brain(b); await wait(sec); m.set_brain(Brain.new())

func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("only="): only = s.trim_prefix("only=")
	await open(["ice_wall", "frost", "chill", "fireball", "flame"])
	take_hands()
	if only in ["", "wall"]: await _wall()
	if only in ["", "wall", "ai"]: await _wall_ai()
	finish()

# ------------------------------------------------------------ стена
func _wall() -> void:
	await fresh(8.0); aim(Vector3(0, 0, 1)); var was := h.mana
	await cast("ice_wall", 0.1); check("пока черпает, стены нет", walls().is_empty() and h.act == Mage.Act.SPELL); await wait(0.6)
	var w := walls()[0] as IceWall if walls().size() == 1 else null
	check("стена стоит под прицелом: %s, половина длины %.2f, маны ушло %.0f" % [w.global_position if w else null, w.half if w else 0.0, was - h.mana], w != null and w.global_position.distance_to(Vector3(0, 0, 1)) < 0.1 and near(w.half, 2.25, 0.02) and near(was - h.mana, 28.0 - 0.7 * Balance.MANA_REGEN, 1.5))
	aim(Vector3(0, 0, -7)); await fresh(8.0); await cast("ice_wall", 0.1); await wait(0.5); w = walls()[0]
	check("дальше восьми метров не встаёт: %.1f м" % w.global_position.distance_to(h.global_position), near(w.global_position.distance_to(h.global_position), Balance.WALL_REACH, 0.1))
	await fresh(8.0); aim(Vector3(0, 0, 1)); act = "ice_wall"; await wait(0.15); act = ""; var x := Hit.make(Hit.Kind.GUST, 5.0, f, h.chest()); x.stagger = 0.4; h.take_hit(x); await wait(0.6)
	check("удар сбил каст: стены нет", walls().is_empty())
	# держит всех
	await fresh(8.0); await put(Vector3(0, 0, 1)); await march(f, Vector2(0, 1), 1.5); check("враг упёрся: z %.2f" % f.global_position.z, f.global_position.z < 0.36 and f.global_position.z > 0.0)
	await fresh(8.0); await put(Vector3(0, 0, 1)); f.global_position = Vector3(0, 0, 0.2); await march(f, Vector2(0, 1), 0.8, true); check("рывком тоже не пройти: z %.2f" % f.global_position.z, f.global_position.z < 0.4)
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); shoot(Projectile.Kind.BOLT); await wait(0.6); check("мана-снаряд остался в стене: снял %.1f, врагу %.0f" % [w.hp_max - w.hp, got(Hit.Kind.BOLT)], near(w.hp_max - w.hp, Balance.BOLT_DAMAGE, 0.1) and got(Hit.Kind.BOLT) == 0.0)
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); shoot(Projectile.Kind.BLADE); await wait(0.5); check("разрез: снял %.1f, врагу %.0f" % [w.hp_max - w.hp, got(Hit.Kind.BLADE)], near(w.hp_max - w.hp, Balance.BLADE_DAMAGE * Balance.WALL_WIND, 0.1) and got(Hit.Kind.BLADE) == 0.0)
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); shoot(Projectile.Kind.WAVE); await wait(0.6); check("волна: снял %.1f, стоит" % (w.hp_max - w.hp), near(w.hp_max - w.hp, Balance.WAVE_DAMAGE * Balance.WALL_WIND, 0.1) and got(Hit.Kind.BLADE) == 0.0)
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); shoot(Projectile.Kind.DRILL, 1.0); await wait(0.6); check("полное сверло: снял %.1f, стоит" % (w.hp_max - w.hp), not w.over and got(Hit.Kind.BLADE) == 0.0)
	# огонь
	for c: float in [0.25, 0.6, 1.0]:
		await fresh(8.0); w = await put(Vector3(0, 0, 1)); f.global_position = Vector3(0, 0, 0.3); shoot(Projectile.Kind.FIREBALL, c); await wait(0.9)
		check("фаербол %.2f: снял %.0f из %.0f, врагу вплотную за стеной %.0f, мне %.0f" % [c, w.hp_max - w.hp, w.hp_max, got(Hit.Kind.FIREBALL), own], w.over == (c > 0.5) and (w.over or near(w.hp_max - w.hp, Balance.fireball_damage(c) * Balance.WALL_FIRE, 8.0)) and got(Hit.Kind.FIREBALL) == 0.0)
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); shoot(Projectile.Kind.FIREBALL, 1.0); await wait(0.9); f.global_position = Vector3(0, 0, -1); shoot(Projectile.Kind.BOLT); await wait(0.5); check("после фаербола путь свободен: врагу %.0f" % got(Hit.Kind.BOLT), got(Hit.Kind.BOLT) > 0.0)
	await fresh(4.5); aim(Vector3(0, 0, -2)); h.global_position = Vector3(0, 0, 3.5); f.global_position = Vector3(0, 0, 0.2); w = await put(Vector3(0, 0, 1)); act = "flame"; var n := 0
	while not w.over and n < 400: await get_tree().physics_frame; n += 1
	check("огнемёт прожёг за %.2f с, врагу за ней пока %.0f" % [n / 120.0 - Balance.FLAME_WINDUP, got(Hit.Kind.FLAME)], near(n / 120.0 - Balance.FLAME_WINDUP, 1.5, 0.25) and got(Hit.Kind.FLAME) == 0.0); act = ""
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); fire_at(1.6); await wait(0.1); check("столб огня под стеной сносит её", w.over)
	await fresh(8.0); var z := fire_at(1.6); await wait(0.1); w = await put(Vector3(0, 0, 1)); await wait(1.0); z.queue_free(); check("горящая земля подтапливает: снято %.0f, мокрая %.2f" % [w.hp_max - w.hp, w.wet], not w.over and w.hp < w.hp_max - 8.0 and w.wet > 0.05)
	var hp := w.hp; Combat.cool(h, w.global_position, w.global_position, 0.5, 0.5, h); check("холод чинит: +%.0f" % (w.hp - hp), near(w.hp - hp, Balance.WALL_HEALS * 0.5, 0.1))
	hp = w.hp; Projectile.shard(h, "x", {vel = Vector3(0, 0, -20), radius = 0.2, life = 1.0, damage = 20.0, school = S.ICE}); await wait(0.5); check("ледяной снаряд её не ломает: %+.0f" % (w.hp - hp), w.hp >= hp)
	# вихрь отскакивает и леденеет, стене ничего
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); var v := Vortex.spawn(h, Vector3(0, 0, -1)); v.global_position = Vector3(0.3, 0, 3.2); var back := false
	for i in 200: await get_tree().physics_frame; back = back or v.vel.z > 0.5
	check("вихрь отскочил (%s) и заледенел (%.2f), стена цела: %.0f" % [back, v.frost, w.hp_max - w.hp], back and v.frost > 0.9 and w.hp == w.hp_max)
	# больше двух не бывает
	await fresh(8.0); var a := await put(Vector3(0, 0, 1)); var b := await put(Vector3(0, 0, 3)); var c3 := await put(Vector3(3, 0, 3)); check("третья стена роняет первую", a.over and not b.over and not c3.over and walls().size() == 2)
	await fresh(8.0); await put(Vector3(0, 0, 1)); await put(Vector3(0, 0, 3)); await put(Vector3(0, 0, -0.5), f); check("чужие стены не в счёт: %d" % walls().size(), walls().size() == 3)
	# кто стоял на месте, того вынесло
	for d: float in [-0.2, 0.2, 0.0]:
		await fresh(8.0); f.global_position = Vector3(0.5, 0, 1.0 + d); await put(Vector3(0, 0, 1)); await wait(0.3)
		check("вынесло: был z %.1f, стал %.2f" % [1.0 + d, f.global_position.z], absf(f.global_position.z - 1.0) > 0.6 and absf(f.global_position.z - 1.0) < 1.1 and (d == 0.0 or signf(f.global_position.z - 1.0) == signf(d)))
	await fresh(8.0); aim(h.global_position + Vector3(0, 0, -0.3)); await cast("ice_wall", 0.1); await wait(0.6); check("под ноги себе не ставится: %.2f м" % walls()[0].global_position.distance_to(h.global_position), near(walls()[0].global_position.distance_to(h.global_position), Balance.WALL_NEAR, 0.05))
	# колонны и край двора
	var bad_ := 0; var least := 9.0; var seen := 0
	for i in 240:
		var p := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * 12.6
		if duel.arena.covers.any(func(q: Vector3) -> bool: return Vector2(q.x - p.x, q.z - p.z).length() < q.y + 0.6): continue
		h.global_position = p; h.yaw = randf() * TAU
		var fit := IceWall.fit(h, p + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.5, 10.0)); var side: Vector3 = (fit.dir as Vector3).cross(Vector3.UP); seen += 1; least = minf(least, fit.half)
		for u: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var e: Vector3 = fit.at + side * fit.half * u * 0.98
			if e.length() > 14.05 or duel.arena.covers.any(func(q: Vector3) -> bool: return Vector2(q.x - e.x, q.z - e.z).length() < q.y - 0.06): bad_ += 1; print("      ", p, " ", fit, " ", e); break
	check("из %d мест ни разу не прошла сквозь камень и за край (плохих %d), самая короткая %.2f" % [seen, bad_, least * 2.0], bad_ == 0)
	# раскол
	for d: float in [4.0, -4.0]:
		await fresh(8.0); w = await put(Vector3(0, 0, 1)); h.global_position = Vector3(0, 0, 1 + d); f.global_position = Vector3(0, 0, 1 - d * 0.5); await wait(0.02); w.crack(h); var many := get_tree().get_nodes_in_group("projectiles").size(); await wait(0.5)
		check("раскол с %s стороны: осколков %d, врагу %.0f, холода %.2f, мне %.0f" % ["одной" if d > 0.0 else "другой", many, got(Hit.Kind.ICE), f.chill, own], many == Balance.WALL_SHARDS and got(Hit.Kind.ICE) >= 14.0 and got(Hit.Kind.ICE) <= 42.0 and f.chill > 0.2 and own == 0.0 and w.over)
	# режимы
	for q: Array in [[Mage.Mode.NONE, 1.0, 1.0, 1.0], [Mage.Mode.ICE, Balance.MODE_WIDE, Balance.MODE_STRONG, 1.0], [Mage.Mode.FIRE, Balance.MODE_NARROW, Balance.MODE_WEAK, Balance.MODE_SHORT]]:
		await fresh(8.0); h.set_mode(q[0]); w = await put(Vector3(0, 0, 1)); check("режим %s: длина %.2f, прочность %.0f, стоит %.1f с" % [Mage.Mode.keys()[q[0]], w.half * 2.0, w.hp_max, w.life], near(w.half * 2.0, 4.5 * q[1], 0.03) and near(w.hp_max, 60.0 * q[2], 0.1) and near(w.life, Balance.WALL_LIFE * q[3], 0.01))
	# тает сама и убирает за собой
	await fresh(8.0); w = await put(Vector3(0, 0, 1)); w.age = w.life - 0.1; await wait(0.3); check("срок вышел, растаяла", w.over and walls().is_empty()); await march(f, Vector2(0, 1), 0.9); check("и больше не держит: z %.2f" % f.global_position.z, f.global_position.z > 1.0)
	await wait(1.6); check("узел убран", not is_instance_valid(w))
	await fresh(8.0); act = "ice_wall"; await wait(0.2); act = ""; h.reset(Vector3(0, 0, 6), Vector3.ZERO); await wait(0.1); check("новый бой посреди каста: чисто", walls().is_empty() and h.act == Mage.Act.NONE)

## Маги и рыцари не застревают о стену, а запереться за двумя можно ненадолго. Стены тут вечные, чтобы видеть, что их именно обошли.
func _wall_ai() -> void:
	var a := AIBrain.new(); f.set_brain(a); a.covers = duel.arena.covers; a.view = duel.camera.outside; h.set_brain(Brain.new()); var k := duel.knights[0]
	var build := func(at: Vector3) -> IceWall: var w := IceWall.raise(h, "ice_wall", at); w.life = 1e6; return w
	# рыцарь рубит стену мечом
	await _go(0, 1); duel.squad.set_physics_process(false); k.set_brain(Brain.new()); h.global_position = Vector3(0, 0, 4); k.global_position = Vector3(0, 0, -0.2); k.yaw = 0.0; var w: IceWall = await build.call(Vector3(0, 0, 1)); await wait(0.3); k._set_act(Knight.Act.SWING); await wait(0.6)
	check("меч оставил зарубку: снял %.0f" % (w.hp_max - w.hp), near(w.hp_max - w.hp, Knight.numbers(Knight.Act.SWING).damage, 0.1)); k.set_brain(_knight_head()); duel.squad.set_physics_process(true)
	var times := []
	for i in 3:
		await _go(0, 1); h.global_position = Vector3(0, 0, 2); k.global_position = Vector3(i - 1.0, 0, -5); build.call(Vector3(0, 0, 0)); var n := 0; var hp := h.hp
		while h.hp >= hp and n < 1200: await get_tree().physics_frame; n += 1
		times.append(snappedf(n / 120.0, 0.1))
	check("рыцарь обошёл стену и ударил, через секунд: %s" % [times], times.max() < 7.0)
	await _go(0, 1); h.global_position = Vector3(0, 0, 12.4); k.global_position = Vector3(0, 0, 7); var l: IceWall = build.call(Vector3(-1.5, 0, 10.9)); var r: IceWall = build.call(Vector3(1.5, 0, 10.9)); var t := 0
	check("за двумя стенами у края не обойти", IceWall.route(k, k.global_position, h.global_position)[1] == INF)
	while not l.over and not r.over and t < 1800: await get_tree().physics_frame; t += 1
	check("заперся: рыцарь прорубил за %.1f с" % (t / 120.0), t < 1500)
	times = []
	for lv in [1, 2, 3]:
		await _go(lv, 0); h.global_position = Vector3(0, 0, 3); f.global_position = Vector3(0.4, 0, -4); build.call(Vector3(0, 0, 0.5)); var n := 0; var blind := 0; var worst := 0
		while n < 1100: await get_tree().physics_frame; n += 1; h.hp = 100.0; blind = blind + 1 if Combat.wall_between(h, h.chest(), f.chest()) else 0; worst = maxi(worst, blind)
		times.append(snappedf(worst / 120.0, 0.1))
	check("маг за стеной не теряется, дольше всего не видел меня, секунд: %s" % [times], times.max() < 6.5)

func _go(lv: int, men: int) -> void: duel.pack = men; duel.start(lv); await wait(1.7)
func _knight_head() -> KnightBrain: var b := KnightBrain.new(); b.covers = duel.arena.covers; b.view = duel.camera.outside; return b
