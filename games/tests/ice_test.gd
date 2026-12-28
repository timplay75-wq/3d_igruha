extends "res://tests/bench.gd"
## Основа льда: холод, заморозка, режимы, ледяной ветер. Сами скиллы проверяют свои сцены.
## godot --headless --fixed-fps 120 --path . res://tests/ice_test.tscn
func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func ice(chill := 0.0, dmg := 0.0, set_up := {}) -> void:
	var x := Hit.make(Hit.Kind.ICE, dmg, h, f.chest()); x.chill = chill; x.breaks_cast = false
	for k: String in set_up: x.set(k, set_up[k])
	f.take_hit(x)
func burn(dmg := 5.0) -> void: var x := Hit.make(Hit.Kind.FIREBALL, dmg, h, f.chest()); x.burns = true; f.take_hit(x)
## Сколько метров враг пройдёт за полсекунды, если идёт вбок.
func walked() -> float:
	var b := Hands.new(); b.does = func(it: Intent) -> void: it.aim = h.chest(); it.move = Vector2(1, 0); it.dash = true
	f.dash_charges = 0.0; f.set_brain(b); await wait(0.15); var a := f.global_position; await wait(0.5); f.set_brain(Brain.new())
	return a.distance_to(f.global_position)
func _ready() -> void:
	await open(Kit.WIND)
	take_hands()
	await fresh(6.0); var full := await walked()
	await fresh(6.0); ice(0.6); var slow := await walked()
	check("холод 0,6 замедляет: %.2f м вместо %.2f" % [slow, full], slow < full * 0.78 and slow > full * 0.5)
	await fresh(6.0); ice(0.6); await wait(1.0 + 0.6 / Balance.CHILL_FADES + 0.2); check("холод уходит сам: %.2f" % f.chill, f.chill == 0.0)
	await fresh(6.0); ice(0.6); ice(0.5); var cold := await walked()
	check("накопился целиком, замёрз и стоит: прошёл %.2f м, замёрзшим ещё %.2f с" % [cold, f.frozen_left], cold < 0.05 and f.frozen())
	await wait(Balance.FREEZE_TIME); check("оттаял сам, холода нет: %.2f" % f.chill, not f.frozen() and f.act == Mage.Act.NONE)
	ice(1.0); check("сразу снова не замёрзнет, только замедлен: %.2f" % f.chill, not f.frozen() and f.chill > 0.5)
	await wait(Balance.FREEZE_AGAIN); ice(1.0); check("через %.0f с замёрзнет опять" % Balance.FREEZE_AGAIN, f.frozen())
	hits.clear(); ice(0.0, 5.0); check("слабый удар лёд не разбил: %.1f" % got(Hit.Kind.ICE), f.frozen() and near(got(Hit.Kind.ICE), 5.0, 0.1))
	hits.clear(); var strong := Hit.make(Hit.Kind.BLADE, 30.0, h, f.chest()); f.take_hit(strong)
	check("сильный разбил и ударил больнее: %.1f" % got(Hit.Kind.BLADE), not f.frozen() and near(got(Hit.Kind.BLADE), 30.0 * Balance.CRACK_DAMAGE) and strong.cracked)
	await fresh(6.0); ice(1.0); hits.clear(); burn(20.0)
	check("огонь растопил, бьёт как обычно: %.1f, горит %s" % [got(Hit.Kind.FIREBALL), f.burn_left > 0.0], not f.frozen() and near(got(Hit.Kind.FIREBALL), 20.0) and f.burn_left > 0.0)
	await fresh(6.0); burn(); ice(0.3); check("холод погасил огонь на нём", f.burn_left == 0.0 and f.chill > 0.25); burn(); check("а огонь прогнал холод", f.chill == 0.0)
	await fresh(6.0); f.shield = true; ice(0.9, 3.0); check("щит пропустил треть холода: %.2f" % f.chill, near(f.chill, 0.9 * Balance.SHIELD_COLD, 0.02) and f.shield)
	ice(0.0, 3.0, {bind = 2.0, freeze = 1.0}); check("оковы и заморозку щит держит", f.bound_left == 0.0 and not f.frozen())
	# ноги примёрзли: колдовать можно, идти и рваться нельзя
	await fresh(6.0); ice(0.0, 0.0, {bind = 1.5}); var stuck := await walked(); f.dash_charges = 2.0
	var b := Hands.new(); b.does = func(it: Intent) -> void: it.aim = h.chest(); it.bolt = true; it.dash = true; it.move = Vector2(1, 0)
	hits.clear(); own = 0.0; f.set_brain(b); await wait(0.6)
	check("ноги примёрзли: прошёл %.2f м, рывков осталось %.0f, а снаряды летят: %.0f урона мне" % [stuck, f.dash_charges, own], stuck < 0.05 and f.dash_charges == 2.0 and own > 0.0); f.set_brain(Brain.new())
	# замёрзший посреди каста теряет его
	await fresh(6.0); b = Hands.new(); b.does = func(it: Intent) -> void: it.aim = h.chest(); it.fireball = true
	f.set_brain(b); await wait(0.6); var was := f.charge; ice(1.0); check("заморозка сбила заряд фаербола: было %.2f, стало %.2f" % [was, f.charge], was > 0.3 and f.charge == 0.0 and f.act == Mage.Act.STAGGER); await wait(0.3); check("замёрзший не колдует", f.act == Mage.Act.STAGGER); f.set_brain(Brain.new())
	# режимы
	for q: Array in [[Mage.Mode.NONE, 20.0, 20.0], [Mage.Mode.FIRE, 26.0, 11.0], [Mage.Mode.ICE, 11.0, 26.0]]:
		await fresh(6.0); h.set_mode(q[0]); burn(20.0); ice(0.0, 20.0); var fire := got(Hit.Kind.FIREBALL); var cold_ := got(Hit.Kind.ICE)
		check("режим %s: огонь %.0f, лёд %.0f" % [Mage.Mode.keys()[q[0]], fire, cold_], near(fire, q[1]) and near(cold_, q[2]))
		var v := Vortex.spawn(h, Vector3(1, 0, 0)); check("  вихрь сразу: жар %.2f, лёд %.2f" % [v.heat, v.frost], (v.heat > 0.4) == (q[0] == Mage.Mode.FIRE) and (v.frost > 0.4) == (q[0] == Mage.Mode.ICE)); v.spend(); f.burn_left = 0.0
		hits.clear(); await cast("blade", 0.2); await wait(0.4); check("  разрез: урон %.1f, горит %s, холода %.2f" % [got(Hit.Kind.BLADE), f.burn_left > 0.0, f.chill], got(Hit.Kind.BLADE) > 10.0 and (f.burn_left > 0.0) == (q[0] == Mage.Mode.FIRE) and (f.chill > 0.2) == (q[0] == Mage.Mode.ICE))
	# вихрь, земля и фаербол под холодом
	await fresh(9.0); var w := Vortex.spawn(h, Vector3(0, 0, -1)); w.vel = Vector3.ZERO; w.global_position = Vector3(0, 0, 3); var life := w.life; Combat.cool(h, w.global_position, w.global_position, 0.5, 1.0, h)
	check("холод заморозил вихрь и укоротил ему жизнь на %.1f с" % (life - w.life), w.frost > 0.9 and near(life - w.life, Balance.ICE_EATS_VORTEX, 0.05)); w.feed(0.4); check("огонь сначала топит лёд: лёд %.2f, жар %.2f" % [w.frost, w.heat], near(w.frost, 0.6, 0.02) and w.heat == 0.0)
	await cast("blade", 0.2); await wait(0.1); var any := [false]
	for p in get_tree().get_nodes_in_group("projectiles"): any[0] = any[0] or (p as Projectile).iced
	check("разрез сквозь ледяной вихрь стал ледяным", any[0] or f.chill > 0.0)
	await fresh(6.0); f.global_position = Vector3(0, 0, 0); f.shield = false; w = Vortex.spawn(h, Vector3(0, 0, -1)); w.vel = Vector3.ZERO; w.global_position = f.global_position; w.freeze(1.0); await wait(2.2)
	check("в ледяном вихре замерзают", f.frozen() or f.chill > 0.9)
	await fresh(9.0); var z := fire_at(3.0); await wait(0.1); var left := z.time_left(); Combat.cool(h, z.global_position, z.global_position, 0.5, 1.0, h); check("холод съел у горящей земли %.1f с" % (left - z.time_left()), near(left - z.time_left(), Balance.ICE_EATS_FIRE, 0.05))
	var ball := Projectile.spawn(h, Projectile.Kind.FIREBALL, 0.8); Combat.cool(h, ball.global_position, ball.global_position, 0.5, 0.5, h); check("и ослабил фаербол: заряд %.2f" % ball.charge, near(ball.charge, 0.3, 0.02))
	finish()
