extends "res://tests/bench.gd"
## Режимы и огненные скиллы: цена, урон, размеры, что с ними делают ветер, лёд и камень, всё ли убирается.
## godot --headless --fixed-fps 120 --path . res://tests/fire_test.tscn
const F := Mage.Mode.FIRE; const I := Mage.Mode.ICE; const N := Mage.Mode.NONE
func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func _ready() -> void:
	await open(Kit.FIRE)
	take_hands()
	await modes()
	await sizes()
	finish()
# ------------------------------------------------------------ режимы
func modes() -> void:
	print("режимы")
	await fresh(6.0); await cast("fire_mode")
	check("огненный режим включён, маны %.1f" % h.mana, h.mode == F and near(h.mana, 100.0 - Balance.MODE_COST, 1.0) and h.spell("fire_mode").on())
	h.mana = 40.0; await wait(1.0); check("за секунду вернулось %.1f маны вместо %.1f" % [h.mana - 40.0, Balance.MANA_REGEN], near(h.mana - 40.0, Balance.MANA_REGEN - Balance.MODE_DRAIN, 0.2))
	var x := Hit.make(Hit.Kind.FIREBALL, 30.0, f, h.chest()); x.stagger = 0.3; h.take_hit(x); await wait(0.5); check("удар режим не сбил", h.mode == F)
	await wait(1.2); var was := h.mana; await cast("ice_mode"); check("ледяной включился и погасил огненный, взял %.1f" % (was - h.mana), h.mode == I and not h.spell("fire_mode").on() and near(was - h.mana, Balance.MODE_COST, 1.0))
	await wait(0.1); was = h.mana; await cast("ice_mode"); check("второе нажатие выключило бесплатно", h.mode == N and h.mana >= was)
	await wait(0.1); h.mana = 5.0; await cast("fire_mode"); check("без маны не включается", h.mode == N and h.mana >= 5.0)
	await wait(0.1); h.mana = 60.0; await cast("fire_mode"); h.mana = 0.0; await wait(0.05); check("мана кончилась, погас сам", h.mode == N)
	h.mana = 100.0; act = "fireball"; await wait(0.5); var c := h.charge; act = ""; var it := h.brain as Hands; var does := it.does
	it.does = func(q: Intent) -> void: does.call(q); q.fireball = true; q.set("fire_mode", true)
	await wait(0.1); check("включается посреди заряда и не сбивает его: %.2f, потом %.2f" % [c, h.charge], h.mode == F and h.act == Mage.Act.CHARGE and h.charge >= c); it.does = does
	await fresh(6.0); check("новый бой выключил", h.mode == N)
	Rules.pick("mode_cost", 1); await cast("fire_mode"); await wait(0.3); check("правило «ничего»: маны %.1f" % h.mana, h.mode == F and h.mana == 100.0); h.set_mode(N); check("  цена словами: %s" % h.spell("fire_mode").price(), h.spell("fire_mode").price() == "маны не стоит")
	Rules.pick("mode_cost", 0); check("  и обычно: %s" % h.spell("fire_mode").price(), h.spell("fire_mode").price() == "12 маны и 5 в секунду")
	Rules.pick("mode_wind", 1); h.set_mode(F); var p := Projectile.spawn(h, Projectile.Kind.BLADE, 0.0); var v := Vortex.spawn(h, Vector3.RIGHT); check("правило «ветер обычный»: разрез и вихрь без огня", not p.lit and v.heat == 0.0); v.spend(); p.queue_free(); Rules.pick("mode_wind", 0)
	Rules.pick("mode_other", 1); check("правило «только слабее»: размер льда %.2f, срок %.2f, сила %.2f" % [h.size(Spells.School.ICE), h.lasts(Spells.School.ICE), h.power(Spells.School.ICE)], h.size(Spells.School.ICE) == 1.0 and h.lasts(Spells.School.ICE) == 1.0 and h.power(Spells.School.ICE) == 0.7); Rules.pick("mode_other", 0)
	Rules.use("new")
## Прежние огненные скиллы в режимах: шире или уже, дольше или короче, и бьют ровно там, где нарисовано.
func sizes() -> void:
	print("размеры прежнего огня")
	for q: Array in [[N, 1.0, 1.0], [F, Balance.MODE_WIDE, 1.0], [I, Balance.MODE_NARROW, Balance.MODE_SHORT]]:
		var who: String = Mage.Mode.keys()[q[0]]; var w: float = q[1]
		await fresh(9.0); h.set_mode(q[0]); var z := FirePillar.spawn(h, f.global_position + Vector3(Balance.PILLAR_RADIUS * w + 0.12, 0, 0)); await wait(Balance.PILLAR_DELAY + 0.05)
		var at_edge := got(Hit.Kind.PILLAR); hits.clear(); var left := z.time_left()
		check("%s: столб радиусом %.2f у края бьёт на %.1f, земля горит %.2f с" % [who, z.radius, at_edge, left + 0.05], near(z.radius, Balance.PILLAR_RADIUS * w, 0.01) and at_edge > 15.0 and near(left, Balance.PILLAR_BURN_TIME * q[2], 0.1))
		await fresh(9.0); h.set_mode(q[0]); z = FirePillar.spawn(h, f.global_position + Vector3(Balance.PILLAR_RADIUS * w + 0.35, 0, 0)); await wait(Balance.PILLAR_DELAY + 0.05); check("  чуть дальше не достал", got(Hit.Kind.PILLAR) == 0.0)
		# мана-снаряд насквозь через середину сгорает, по краю проходит
		await fresh(9.0); h.set_mode(q[0]); z = FirePillar.spawn(h, Vector3(0, 0, 3)); z.age = Balance.PILLAR_DELAY; await wait(0.05); var a := Vector3(0, 1, 6.5); var b := Vector3(0, 1, -0.5); var off := Vector3(z.radius * 0.95, 0, 0)
		check("  снаряд через середину сгорит, по краю пройдёт", Combat.burns_bolt(h, a, b) and not Combat.burns_bolt(h, a + off, b + off))
		await fresh(9.0); h.set_mode(q[0]); var ball := Projectile.spawn(h, Projectile.Kind.FIREBALL, 1.0); var r := Balance.FIREBALL_BLAST_MAX * w
		check("  фаербол: шар %.2f, взрыв %.2f м" % [ball.radius, ball.blast()], near(ball.radius, Balance.FIREBALL_RADIUS_MAX * w, 0.01) and near(ball.blast(), r, 0.01)); ball.queue_free()
		for k: Array in [[r + 0.25, true], [r + 0.55, false]]:
			await fresh(9.0); h.set_mode(q[0]); hits.clear(); ball = Projectile.spawn(h, Projectile.Kind.FIREBALL, 1.0); ball.global_position = f.chest() + Vector3(k[0], 0, 0); ball._burst(Vector3.UP, null)
			check("  взрыв в %.2f м от врага: %.1f" % [k[0], got(Hit.Kind.FIREBALL)], (got(Hit.Kind.FIREBALL) > 0.0) == k[1])
		for k: Array in [[Balance.FLAME_RANGE * w + 0.3, true], [Balance.FLAME_RANGE * w + 0.6, false]]:
			await fresh(k[0]); h.set_mode(q[0]); act = "flame"; await wait(0.6); act = ""
			check("  огнемёт на %.2f м: %.1f" % [k[0], got(Hit.Kind.FLAME)], (got(Hit.Kind.FLAME) > 1.0) == k[1]); await wait(0.3)
	h.set_mode(N)
