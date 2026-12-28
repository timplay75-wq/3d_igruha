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
	if only in ["", "frost"]: await _frost()
	if only in ["", "chill"]: await _chill()
	if only in ["", "wind"]: await _wind()
	if only in ["", "score"]: await _score()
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
	var a := AIBrain.new(); f.set_brain(a); a.covers = duel.arena.covers; a.view = duel.camera.outside; h.set_brain(Brain.new()); var k := man()
	var build := func(at: Vector3) -> IceWall: var w := IceWall.raise(h, "ice_wall", at); w.life = 1e6; return w
	# рыцарь рубит стену мечом
	await _go(0, 1); duel.squad.set_physics_process(false); k.set_brain(Brain.new()); h.global_position = Vector3(0, 0, 4); k.global_position = Vector3(0, 0, -0.2); k.yaw = 0.0; var w: IceWall = await build.call(Vector3(0, 0, 1)); await wait(0.3); k._set_act(Knight.Act.SWING); await wait(0.6)
	check("меч оставил зарубку: снял %.0f" % (w.hp_max - w.hp), near(w.hp_max - w.hp, k.blow(Knight.Act.SWING).damage, 0.1)); k.set_brain(_knight_head()); duel.squad.set_physics_process(true)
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

## Снова одни маги, враг стоит, руки героя водит сценарий.
func _calm() -> void:
	f.set_brain(AIBrain.new()); await _go(1, 0); f.set_brain(Brain.new())
	var b := Hands.new(); b.does = func(it: Intent) -> void:
		it.aim = f.chest() + turn; it.ground = f.global_position + turn
		if act != "": it.set(act, true)
	h.set_brain(b)
func _go(lv: int, men: int) -> void: crew(lv, men); duel.start(); await wait(1.7)
func _knight_head() -> KnightBrain: var b := KnightBrain.new(); b.covers = duel.arena.covers; b.view = duel.camera.outside; return b

# ------------------------------------------------------------ мороз по земле
## Наледь от героя прямо к врагу, уже добежала.
func strip(sec := 0.9) -> FrostStrip: var s := FrostStrip.run(h, "frost"); await wait(sec); return s

func _frost() -> void:
	await _calm()
	await fresh(6.0); turn = Vector3.ZERO; var was := h.mana
	act = "frost"; await wait(0.2); act = ""; check("пока рука не ударила, наледи нет", Combat.fields(self).is_empty() and h.act == Mage.Act.SPELL); await wait(0.15); var s := Combat.fields(self)[0] as FrostStrip
	check("побежала, цена %.0f" % (was - h.mana), s != null and near(was - h.mana, Balance.FROST_COST - 0.35 * Balance.MANA_REGEN, 1.0)); await wait(0.15); check("за 0,2 с фронт прошёл %.1f м, врага в 6 м ещё не достал" % s.done, s.done > 1.5 and s.done < 3.5 and got(Hit.Kind.ICE) == 0.0)
	await wait(0.4); check("накрыло: %.0f урона, холод %.2f, мне %.0f" % [got(Hit.Kind.ICE), f.chill, own], near(got(Hit.Kind.ICE), Balance.FROST_DAMAGE, 0.1) and f.chill > 0.3 and own == 0.0); check("дорожка %.1f м, ширина от %.1f до %.1f" % [s.done, s.half(0.0) * 2.0, s.half(s.full) * 2.0], near(s.done, 8.0, 0.1) and near(s.half(0.0) * 2.0, 1.4, 0.01) and near(s.half(s.full) * 2.0, 2.6, 0.01))
	h.global_position = Vector3(0, 0, 2); await wait(2.0); check("стоит на ней: холод %.2f, держится и сам не замораживает" % f.chill, near(f.chill, Balance.FROST_HOLDS, 0.03) and not f.frozen() and near(got(Hit.Kind.ICE), Balance.FROST_DAMAGE, 0.1)); check("хозяин вязнет на своей: %.2f" % h.chill, near(h.chill, Balance.FROST_HOLDS, 0.03))
	f.global_position = Vector3(4, 0, -2); await wait(Balance.CHILL_STAYS + 0.6 / Balance.CHILL_FADES + 0.1); check("сошёл, холод ушёл: %.2f" % f.chill, f.chill == 0.0)
	await wait(0.3); check("через пять секунд растаяла", s.over and Combat.fields(self).is_empty()); await wait(1.7); check("узел убран", not is_instance_valid(s))
	await fresh(6.0); f.shield = true; f.mana = 100.0; await strip(1.2); check("под щитом вязнет слабее: %.2f" % f.chill, f.chill < 0.3 and f.shield); f.shield = false
	await fresh(6.0); f.burn_left = 3.0; f._burn_src = h; await strip(1.0); check("наледь погасила на нём огонь", f.burn_left == 0.0)
	# сбоку и позади не задевает
	await fresh(6.0); f.global_position = Vector3(2.4, 0, 0); await strip(); check("в стороне не достаёт: %.0f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) == 0.0)
	# о камень останавливается
	var c: Vector3 = duel.arena.covers[1]; await fresh(6.0); h.global_position = Vector3(c.x, 0, c.z + 3.6); h.yaw = PI; f.global_position = Vector3(c.x, 0, c.z - 1.6); s = await strip(); check("колонна остановила: %.1f м, за ней цел" % s.done, s.done < 2.6 and got(Hit.Kind.ICE) == 0.0)
	await fresh(8.0); await put(Vector3(0, 0, 2)); s = await strip(); check("и ледяная стена тоже: %.1f м" % s.done, s.done < 3.4)
	# огонь
	await fresh(6.0); var z := fire_at(0.0); await wait(0.1); check("земля горит", z.burning()); s = await strip(0.6); check("наледь погасила её", not z.burning())
	await fresh(6.0); s = await strip(); var left := s.life; Combat.heat(h, s.head(), s.head(), 1.0, 0.3, h); check("жар 0,3 отнял %.1f с" % (left - s.life), near(left - s.life, 1.5, 0.01)); Combat.explode(h, Vector3(0, 1.1, 0), 2.0, 70.0, Hit.Kind.FIREBALL, h, null, 1.0, 0.0); await wait(0.05); check("полный фаербол растопил всю", s.over)
	await fresh(6.0); f.global_position = Vector3(8, 0, 0); s = await strip(); turn = Vector3(-8, 0, -2); act = "flame"; var n := 0
	while not s.over and n < 400: await get_tree().physics_frame; n += 1
	act = ""; turn = Vector3.ZERO; check("огнемёт топит за %.1f с" % (n / 120.0), n / 120.0 > 0.6 and n / 120.0 < 1.6)
	# ветер
	await fresh(6.0); s = await strip(); var b := shoot(Projectile.Kind.BLADE); await wait(0.1); check("разрез над ней стал ледяным", b.iced)
	await fresh(6.0); s = await strip(); var v := Vortex.spawn(h, Vector3(0, 0, -1)); await wait(1.0); check("вихрь над ней леденеет: %.2f" % v.frost, v.frost > 0.3); v.spend()
	for q: Array in [["на ней", 1.5, true], ["в 2 м за краем", -4.6, true], ["в 5 м за краем", -9.6, false], ["за спиной", 8.5, false]]:
		await fresh(6.0); f.global_position = Vector3(5, 0, 0); s = await strip(0.8); h.global_position = Vector3(0, 0, 5.0); f.global_position = Vector3(0.2, 0, q[1]); hits.clear(); left = s.life; s.blow(Vector3(0, 0, -1), h)
		check("порыв, враг %s: крошка %.0f, холод %.2f, наледи меньше на %.0f с" % [q[0], got(Hit.Kind.ICE), f.chill, left - s.life], near(got(Hit.Kind.ICE), 6.0 if q[2] else 0.0, 0.1) and near(left - s.life, 1.0, 0.01))
	await fresh(6.0); h.global_position = Vector3(0, 0, 3.0); s = await strip(0.8); f.global_position = Vector3(0, 0, 1.0); hits.clear(); await cast("gust", 0.1); await wait(0.3); check("порыв скиллом: ветер %.0f и крошка %.0f" % [got(Hit.Kind.GUST), got(Hit.Kind.ICE)], got(Hit.Kind.GUST) > 0.0 and near(got(Hit.Kind.ICE), 6.0, 0.1))
	# раскол
	await fresh(6.0); s = await strip(); hits.clear(); own = 0.0; h.global_position = Vector3(0.3, 0, 3); s.crack(h); check("шипы: врагу %.0f, мне на ней %.0f" % [got(Hit.Kind.ICE), own], near(got(Hit.Kind.ICE), 14.0, 0.1) and near(own, 14.0, 0.1) and s.over)
	await fresh(6.0); f.global_position = Vector3(2.5, 0, -1); s = await strip(); s.crack(h); check("кто рядом, а не на ней, цел: %.0f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) == 0.0)
	# сбить и режимы
	await fresh(6.0); act = "frost"; await wait(0.12); act = ""; var x := Hit.make(Hit.Kind.GUST, 5.0, f, h.chest()); x.stagger = 0.4; h.take_hit(x); await wait(0.6); check("удар сбил каст", Combat.fields(self).is_empty())
	for q: Array in [[Mage.Mode.ICE, Balance.MODE_WIDE, Balance.MODE_STRONG, 1.0], [Mage.Mode.FIRE, Balance.MODE_NARROW, Balance.MODE_WEAK, Balance.MODE_SHORT]]:
		await fresh(5.0); h.set_mode(q[0]); s = FrostStrip.run(h, "frost"); left = s.life; await wait(1.2); check("режим %s: длина %.1f, лежит %.1f с, урон %.1f, вязнут до %.2f" % [Mage.Mode.keys()[q[0]], s.done, left, got(Hit.Kind.ICE), f.chill], near(s.done, 8.0 * q[1], 0.1) and near(left, Balance.FROST_LIFE * q[3], 0.01) and near(got(Hit.Kind.ICE), Balance.FROST_DAMAGE * q[2], 0.1) and near(f.chill, 0.6 * q[2], 0.03))
	# враги её обходят, но не застревают
	await fresh(6.0); s = FrostStrip.run(h, "frost"); await wait(0.1); check("враг знает, что фронт у него через %.2f с" % s.strikes_in(), near(s.strikes_in(), Field.flat(f.global_position - s.head()).length() / Balance.FROST_SPEED, 0.02)); check("опасность: на пути фронта %.1f, в стороне %.1f" % [s.danger(Vector3(0.2, 0, -1), Vector3.ZERO, 0.4), s.danger(Vector3(3, 0, -1), Vector3.ZERO, 0.4)], s.danger(Vector3(0.2, 0, -1), Vector3.ZERO, 0.4) > 2.0 and s.danger(Vector3(3, 0, -1), Vector3.ZERO, 0.4) == 0.0)
	f.set_brain(AIBrain.new()); man().set_brain(_knight_head()); await _go(0, 1); h.set_brain(Brain.new()); h.global_position = Vector3(0, 0, 4); h.yaw = PI; duel.knights[0].global_position = Vector3(0, 0, -5); s = FrostStrip.run(h, "frost"); s.life = 1e6; n = 0; var hp := h.hp
	while h.hp >= hp and n < 1200: await get_tree().physics_frame; n += 1
	check("рыцарь дошёл по наледи и ударил через %.1f с" % (n / 120.0), n < 900)

# ------------------------------------------------------------ холод вокруг
func ring() -> ChillRing:
	for q in Combat.fields(self): if q is ChillRing: return q as ChillRing
	return null
## Включён, враг в dist метрах, прошло sec секунд.
func frosty(dist: float, sec: float) -> ChillRing: await fresh(dist); await cast("chill", 0.1); await wait(sec - 0.1); return ring()

func _chill() -> void:
	await _calm()
	await fresh(2.2); var was := h.mana; act = "chill"; await wait(0.05); var r := ring()
	check("включился сразу, руки свободны, ушло %.1f маны" % (was - h.mana), r != null and h.spell("chill").on() and h.act == Mage.Act.NONE and near(was - h.mana, Balance.CHILL_COST, 0.3)); await wait(0.5); act = ""
	check("пока клавиша зажата, он не мигает", ring() == r and not r.over); await wait(0.45); check("за секунду рядом: урона %.1f, холод %.2f, мне %.1f" % [got(Hit.Kind.ICE), f.chill, own], near(got(Hit.Kind.ICE), 3.0, 0.8) and near(f.chill, 0.35, 0.09) and own == 0.0 and h.chill == 0.0)
	var n := 0
	while not f.frozen() and n < 600: await get_tree().physics_frame; n += 1
	check("заморозил через %.1f с" % (1.0 + n / 120.0), 1.0 + n / 120.0 > 2.4 and 1.0 + n / 120.0 < 3.4); was = h.mana; await wait(1.0); check("мана почти стоит: %+.1f за секунду" % (h.mana - was), near(h.mana - was, Balance.MANA_REGEN - Balance.CHILL_DRAIN, 0.1))
	var x := Hit.make(Hit.Kind.GUST, 5.0, f, h.chest()); x.stagger = 0.4; h.take_hit(x); await wait(0.6); check("ударом его не сбить", ring() == r and not r.over)
	h.global_position += Vector3(1.5, 0, 0); await wait(0.05); check("ходит за магом", Field.flat(r.global_position - h.global_position).length() < 0.05)
	await cast("chill", 0.05); check("второе нажатие выключает", r.over and ring() == null and not h.spell("chill").on()); await wait(1.6); check("узел убран", not is_instance_valid(r))
	r = await frosty(9.0, 0.3); h.mana = 0.2; await wait(0.8); check("кончилась мана: выключился, маны %.1f" % h.mana, r.over and h.mana > 0.0)
	await fresh(9.0); h.mana = 5.0; await cast("chill", 0.05); check("на включение не хватило: маны %.1f, круга нет" % h.mana, ring() == null and h.mana > 5.0)
	for q: Array in [[3.1, true], [3.8, false]]: await frosty(q[0], 1.1); check("враг в %.1f м: урона %.1f" % [q[0], got(Hit.Kind.ICE)], (got(Hit.Kind.ICE) > 0.0) == q[1])
	var c: Vector3 = duel.arena.covers[1]; await fresh(6.0); h.global_position = Vector3(c.x, 0, c.z + c.y + 0.55); f.global_position = Vector3(c.x, 0, c.z - c.y - 0.55); await cast("chill", 0.1); await wait(1.0); check("за колонной в %.1f м не достаёт: %.1f" % [h.global_position.distance_to(f.global_position), got(Hit.Kind.ICE)], got(Hit.Kind.ICE) == 0.0 and h.global_position.distance_to(f.global_position) < Balance.CHILL_RADIUS)
	await fresh(2.2); f.shield = true; f.mana = 100.0; await cast("chill", 0.1); await wait(1.4); check("под щитом слабее: холод %.2f, щит стоит" % f.chill, f.shield and f.chill > 0.05 and f.chill < 0.25); f.shield = false
	# огонь
	await fresh(6.0); var z := fire_at(0.5); await wait(0.1); check("рядом горит земля", z.burning()); await cast("chill", 0.1); await wait(0.8); check("холод погасил её", not is_instance_valid(z) or not z.burning())
	var hurt := []
	for on: bool in [false, true]:
		await fresh(8.0); if on: await cast("chill", 0.1); await wait(0.4)
		own = 0.0; f.intent.aim = h.chest(); shoot(Projectile.Kind.FIREBALL, 0.8, f); await wait(1.2); hurt.append(own)
	check("чужой фаербол 0,8 бьёт %.0f, а сквозь холод %.0f" % hurt, hurt[0] > 20.0 and hurt[1] < hurt[0] * 0.75 and hurt[1] > 0.0)
	await fresh(8.0); await cast("chill", 0.1); await wait(0.4); var ball := shoot(Projectile.Kind.FIREBALL, 1.0); await wait(0.15); check("свой фаербол цел: заряд %.2f" % ball.charge, ball.charge == 1.0)
	await wait(1.0); r = await frosty(2.2, 1.0); r.warm(0.5, f); var low := r.power; await wait(0.9); check("жар 0,5 прогнал холод до %.2f, за 0,9 с вернулся до %.2f" % [low, r.power], near(low, 0.4, 0.05) and near(r.power, 0.85, 0.05))
	for i in 20: Combat.heat(h, f.global_position, h.global_position, 0.5, 0.1, f); await wait(0.1)
	hits.clear(); await wait(0.1); for i in 5: Combat.heat(h, f.global_position, h.global_position, 0.5, 0.1, f); await wait(0.1)
	check("под струёй огня холода почти нет: %.2f, урона %.1f" % [r.power, got(Hit.Kind.ICE)], r.power < 0.25 and got(Hit.Kind.ICE) < 0.4)
	# ветер
	await fresh(8.0); await cast("chill", 0.1); await wait(0.3); var b := shoot(Projectile.Kind.BLADE); await wait(0.1); check("разрез сквозь него стал ледяным", b.iced)
	# режимы, смерть, новый бой
	for q: Array in [[Mage.Mode.ICE, Balance.MODE_WIDE, Balance.MODE_STRONG], [Mage.Mode.FIRE, Balance.MODE_NARROW, Balance.MODE_WEAK]]:
		await fresh(2.0); h.set_mode(q[0]); await cast("chill", 0.1); await wait(0.95); r = ring(); check("режим %s: круг %.2f м, урона %.1f, холод %.2f" % [Mage.Mode.keys()[q[0]], r.radius, got(Hit.Kind.ICE), f.chill], near(r.radius, 3.2 * h.size(Spells.School.ICE) if h.deep() else 3.2 * q[1], 0.01) and near(got(Hit.Kind.ICE), 3.0 * h.power(Spells.School.ICE) if h.deep() else 3.0 * q[2], 0.8) and near(f.chill, 0.35 * (h.power(Spells.School.ICE) if h.deep() else q[2]), 0.1))
	r = await frosty(9.0, 0.3); h.reset(Vector3(0, 0, 6), Vector3.ZERO); check("новый бой: выключен", r.over and not h.spell("chill").on())
	r = await frosty(9.0, 0.3); check("опасность: рядом %.1f, у края %.1f, снаружи %.1f, хозяину %.1f" % [r.danger(h.global_position + Vector3(0.8, 0, 0), Vector3.ZERO, 0.4), r.danger(h.global_position + Vector3(3.2, 0, 0), Vector3.ZERO, 0.4), r.danger(h.global_position + Vector3(4, 0, 0), Vector3.ZERO, 0.4), r.danger(h.global_position, Vector3.ZERO, 0.4)], r.danger(h.global_position + Vector3(0.8, 0, 0), Vector3.ZERO, 0.4) > r.danger(h.global_position + Vector3(3.2, 0, 0), Vector3.ZERO, 0.4) and r.danger(h.global_position + Vector3(4, 0, 0), Vector3.ZERO, 0.4) == 0.0 and r.danger(h.global_position, Vector3.ZERO, 0.4) == 0.0)
	# рыцаря он тормозит, но не отпугивает
	f.set_brain(AIBrain.new()); man().set_brain(_knight_head()); await _go(0, 1); h.set_brain(Brain.new()); h.global_position = Vector3(0, 0, 4); h.yaw = PI; duel.knights[0].global_position = Vector3(0, 0, -5); h.spell("chill").press(); n = 0; var hp := h.hp
	while h.hp >= hp and n < 1200: await get_tree().physics_frame; n += 1
	check("рыцарь вошёл в холод и ударил через %.1f с, холод на нём %.2f" % [n / 120.0, duel.knights[0].chill], n < 900 and duel.knights[0].chill > 0.0)
	r = ring(); h.hp = 1.0; x = Hit.make(Hit.Kind.GUST, 50.0, f, h.chest()); h.take_hit(x); await wait(0.1); check("хозяин погиб, круга нет", not h.alive() and (r == null or r.over))

# ------------------------------------------------------------ вид ледяного ветра
func wake(p: Projectile) -> Node:
	for n in p.get_children(): if n is IceGroundFx.Wake and not n.is_queued_for_deletion(): return n
	return null

func _wind() -> void:
	await _calm(); await fresh(9.0); f.global_position = Vector3(8, 0, 0); await wait(3.0)
	var was := Fx.world.get_child_count()
	for k: Projectile.Kind in [Projectile.Kind.BLADE, Projectile.Kind.WAVE, Projectile.Kind.DRILL]:
		await fresh(9.0); f.global_position = Vector3(8, 0, 0); h.set_mode(Mage.Mode.ICE); var p := shoot(k, 1.0); h.blade_fired.emit(p); await wait(0.02)
		check("%s родился ледяным, след за ним есть" % Projectile.Kind.keys()[k], p.iced and wake(p) != null)
		p.catch_fire(); await get_tree().physics_frame; check("огонь растопил: просто ветер, следа нет", not p.iced and not p.lit and wake(p) == null)
		p.ice_over(); await get_tree().physics_frame; check("снова сквозь лёд: след вернулся", p.iced and wake(p) != null); p.iced_over.emit(); check("второй раз не одевается", p.get_children().filter(func(n: Node) -> bool: return n is IceGroundFx.Wake).size() == 1)
		p.veer(0.7); await wait(1.0); h.set_mode(Mage.Mode.NONE)
	await fresh(9.0); f.global_position = Vector3(8, 0, 0); var s := await strip(0.3); var b := shoot(Projectile.Kind.BLADE); h.blade_fired.emit(b); await wait(0.06); check("над наледью оделся в лёд на лету", b.iced and wake(b) != null); s.end(false); await wait(0.8)
	await fresh(9.0); f.global_position = Vector3(8, 0, 0); h.set_mode(Mage.Mode.ICE); var v := Vortex.spawn(h, Vector3(0, 0, -1)); h.vortex_placed.emit(v); await wait(0.8); v.feed(1.0); await wait(0.5); v.freeze(1.0); await wait(0.5); check("вихрь: лёд, жар и снова лёд %.2f" % v.frost, v.frost > 0.0 and v.heat == 0.0); v.spend(); h.set_mode(Mage.Mode.NONE)
	await fresh(9.0); await wait(4.0); check("после всего на арене ничего не осталось: было %d, стало %d" % [was, Fx.world.get_child_count()], Fx.world.get_child_count() <= was + 1)

# ------------------------------------------------------------ счёт
func _score() -> void:
	await _calm(); var hit: Dictionary = duel.score.hit
	await fresh(6.0); hit.ice_wall = 0.0; hit.frost = 0.0; hit.chill = 0.0
	var w := await put(Vector3(0, 0, 0.6)); w.crack(h); await wait(0.8); check("раскол стены: осколков попало на %.0f, в счёт %d" % [got(Hit.Kind.ICE), hit.ice_wall], got(Hit.Kind.ICE) > 10.0 and hit.ice_wall == 1.0)
	await fresh(6.0); var s := await strip(); s.blow(Vector3(0, 0, -1), h); await wait(0.2); s.crack(h); check("наледь: фронт, крошка и шипы на %.0f, в счёт %d" % [got(Hit.Kind.ICE), hit.frost], near(got(Hit.Kind.ICE), Balance.FROST_DAMAGE + Balance.FROST_GUST_DAMAGE + Balance.FROST_SPIKES, 0.1) and hit.frost == 1.0)
	await frosty(2.0, 2.0); check("холод: %.0f урона, в счёт %d" % [got(Hit.Kind.ICE), hit.chill], got(Hit.Kind.ICE) > 4.0 and hit.chill == 1.0)
