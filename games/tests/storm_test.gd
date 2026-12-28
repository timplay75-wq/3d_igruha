extends "res://tests/bench.gd"
## Ветер: правки прежних скиллов, ветер в режимах и сквозь стихии, ураган, веер разрезов, шаг ветра. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/storm_test.tscn [-- only=sweep,rift]
var only: PackedStringArray = []
func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func blade() -> float: return got(Hit.Kind.BLADE)
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("only="): only = s.trim_prefix("only=").split(",")
	await open(Kit.WIND)
	take_hands()
	for part: String in ["sweep", "rift", "wave", "temper", "hurricane", "fan", "step"]:
		if only.is_empty() or part in only: await call("_" + part)
	finish()
## Удар по мне посреди моего каста.
func poke(kind: Hit.Kind, dmg: float, stagger := 0.0) -> void:
	var x := Hit.make(kind, dmg, f, h.chest()); x.stagger = stagger; h.take_hit(x)
# ------------------------------------------------------------ взмах
func _sweep() -> void:
	await fresh(3.5); var at := [h.clock, -1.0]; var note := func(_g: Array[Fighter], _l: bool) -> void: at[1] = h.clock - at[0]
	h.swept.connect(note); await cast("sweep"); await wait(0.48); var busy := h.act == Mage.Act.SWEEP; await wait(0.1)
	check("взмах бьёт через %.2f с, руки свободны через 0,6: %s, урон %.0f" % [at[1], h.act == Mage.Act.NONE, blade()], near(at[1], 0.24 / Balance.GALE_PURE, 0.02) and h.act == Mage.Act.NONE and near(blade(), Balance.SWEEP_DAMAGE))
	for q: Array in [["мана-снаряд", Hit.Kind.BOLT, 9.0, 0.0, true], ["кулак", Hit.Kind.PUNCH, 4.0, 0.2, true], ["сильный удар", Hit.Kind.BLADE, 16.0, 0.0, false], ["порыв", Hit.Kind.GUST, 5.0, 0.22, false], ["третий кулак", Hit.Kind.PUNCH, 4.0, 0.32, false]]:
		await fresh(3.5); act = "sweep"; await wait(0.12); act = ""; poke(q[1], q[2], q[3]); await wait(0.6)
		check("%s по замаху: взмах %s, урон врагу %.0f" % [q[0], "прошёл" if blade() > 0.0 else "сбит", blade()], (blade() > 0.0) == q[4] and own > 0.0)
	await fresh(3.5); h.shield = true; h.mana = h.skill_cost(Mage.Skill.SWEEP) + 5.0; act = "sweep"; await wait(0.12); act = ""; poke(Hit.Kind.BOLT, 9.0); await wait(0.6)
	check("щит сломали последним снарядом, взмах сбит: %.0f" % blade(), blade() == 0.0 and not h.shield)
	Rules.pick("sweep_pace", 1); await fresh(3.5); act = "sweep"; await wait(0.12); act = ""; poke(Hit.Kind.BOLT, 9.0); await wait(0.8); var knocked := blade()
	await fresh(3.5); await cast("sweep"); await wait(0.8)
	check("правило «как было»: снаряд сбил (%.0f), а целый взмах бьёт на %.0f" % [knocked, blade()], knocked == 0.0 and near(blade(), 30.0))
	Rules.pick("sweep_pace", 2); await fresh(3.5); at[0] = h.clock; await cast("sweep"); await wait(0.5)
	check("правило «ещё быстрее»: через %.2f с, урон %.0f" % [at[1], blade()], near(at[1], 0.16, 0.03) and near(blade(), 20.0)); Rules.use("new"); h.swept.disconnect(note)
# ------------------------------------------------------------ рассечение
func _rift() -> void:
	for look in 3:
		Rules.pick("rift_look", look); await fresh(5.0); await wait(1.5); var before := Fx.world.get_child_count()
		await cast("rift"); await wait(0.2); var drawn := Fx.world.get_child_count() - before; await wait(0.3); var dmg := blade(); await wait(1.6)
		check("рассечение, вид %d: урон %.0f, до удара видно %d, потом убрано всё (%d)" % [look, dmg, drawn, Fx.world.get_child_count() - before], near(dmg, Balance.RIFT_DAMAGE) and drawn >= 1 and Fx.world.get_child_count() <= before)
	Rules.use("new")
# ------------------------------------------------------------ волна
## Герой и враг по разные стороны колонны (-5.7, -3.9). off: на сколько враг в стороне от неё, aim: на сколько в стороне летит волна.
func _behind(off: float, aim: float) -> void:
	await fresh(6.0); h.global_position = Vector3(-1.6, 0, -3.9 + aim); f.global_position = Vector3(-8.2, 0, -3.9 + off); turn = Vector3(0, 0, aim - off)
	for m: Mage in [h, f]: m.reset_physics_interpolation()
	await wait(0.1); await cast("wave"); await wait(0.9); turn = Vector3.ZERO
func _wave() -> void:
	await fresh(5.0); var at := [h.clock, -1.0]; h.blade_fired.connect(func(_p: Projectile) -> void: at[1] = h.clock - at[0], CONNECT_ONE_SHOT)
	await cast("wave"); await wait(0.42); act = "bolt"; await wait(0.2); act = ""; await wait(0.5)
	check("волна вылетает через %.2f с, урон %.0f, следом сразу снаряд %.0f" % [at[1], blade(), got(Hit.Kind.BOLT)], near(at[1], 0.28, 0.03) and near(blade(), 30.0) and got(Hit.Kind.BOLT) > 0.0)
	for q: Array in [[0.0, 0.0, 0.0, "прямо за колонной цел"], [1.5, 0.0, 30.0, "рядом с колонной достало крылом"], [0.0, 1.3, 0.0, "крыло сквозь колонну не бьёт"], [1.3, 1.3, 30.0, "мимо колонны серединой"]]:
		await _behind(q[0], q[1]); check("волна и колонна, %s: %.0f" % [q[3], blade()], near(blade(), q[2]))
	await wait(0.6); check("куски волны за собой убрали", get_tree().get_nodes_in_group("projectiles").is_empty())
	await fresh(6.0); h.global_position = Vector3(-1.6, 0, -3.9); f.global_position = Vector3(-8.2, 0, -2.4); turn = Vector3(0, 0, -1.5); var two := dummy(Vector3(-8.2, 0, -5.4))
	for m: Fighter in [h, f, two]: m.reset_physics_interpolation()
	duel.score.watch(two); await wait(0.1); duel.score.clear(); await cast("wave"); await wait(0.9); turn = Vector3.ZERO
	check("куски волны задели двоих (%.0f и %.0f), а в счёте одно попадание: %s" % [blade(), two.hp_max - two.hp, duel.score.words("wave")], blade() > 0.0 and two.hp < two.hp_max and duel.score.words("wave") == "1 из 1"); two.queue_free()
	Rules.pick("wave_pace", 1); await _behind(1.5, 0.0); check("правило «как было»: колонна гасит волну целиком: %.0f" % blade(), blade() == 0.0); Rules.use("new")
# ------------------------------------------------------------ порыв, взмах и рассечение в режимах и сквозь стихии
## Пятно огня или льда для проверки: круг радиусом 1,2 м.
class Patch extends Field:
	var ice := false; var got := 0.0
	func hot() -> bool: return not ice
	func cold() -> bool: return ice
	func covers(a: Vector3, b: Vector3, wide: float) -> bool: return gap(global_position, a, b) < 1.2 + wide
	func warm(k: float, _who: Mage) -> void: got += k
	func cool(k: float, _who: Mage) -> void: got -= k
func patch(ice: bool, z: float) -> Patch:
	var p := Patch.new(); p.ice = ice; p.place(h, "", Vector3(0, 0, z)); return p
func _temper() -> void:
	var strong := Balance.MODE_STRONG
	for q: Array in [["gust", Hit.Kind.GUST, 5.0, 9.0, 0.35], ["sweep", Hit.Kind.BLADE, 24.0, 36.0, 0.5], ["rift", Hit.Kind.BLADE, 30.0, 45.0, 0.6]]:
		for mode in 3:
			await fresh(3.4); h.set_mode(mode as Mage.Mode); await cast(q[0]); await wait(0.46); var dmg := got(q[1]); var cold: float = [0.0, 0.0, q[4] * strong][mode]
			check("%s, режим %d: урон %.0f, горит %s, холод %.2f" % [q[0], mode, dmg, f.burn_left > 0.0, f.chill], near(dmg, q[3] if mode == 1 else q[2]) and (f.burn_left > 0.0) == (mode == 1) and near(f.chill, cold, 0.03))
	for q: Array in [["sweep", true, 24.0, 0.5], ["rift", true, 30.0, 0.6], ["sweep", false, 36.0, 0.0], ["rift", false, 45.0, 0.0]]:
		await fresh(3.4); patch(q[1], -1.6); await cast(q[0]); await wait(0.5)
		check("%s сквозь %s без режима: урон %.0f, холод %.2f" % [q[0], "лёд" if q[1] else "огонь", blade(), f.chill], near(blade(), q[2]) and near(f.chill, q[3], 0.03))
	await fresh(3.4); h.set_mode(Mage.Mode.ICE); patch(false, -1.6); await cast("sweep"); await wait(0.5)
	check("ледяной взмах сквозь огонь просто тает: урон %.0f, холод %.2f" % [blade(), f.chill], near(blade(), 24.0) and f.chill == 0.0 and f.burn_left == 0.0)
	for mode in [1, 2]:
		await fresh(4.0); h.set_mode(mode as Mage.Mode); var p := patch(mode == 1, 0.5); var v := Vortex.spawn(h, Vector3.FORWARD); v.global_position = Vector3(0.5, 0, 0); await cast("gust"); await wait(0.3)
		check("порыв в режиме %d отдал пятну %.2f, вихрю жара %.2f, холода %.2f" % [mode, p.got, v.heat, v.frost], near(absf(p.got), 0.35, 0.01) and (p.got > 0.0) == (mode == 1) and (v.heat if mode == 1 else v.frost) > 0.3)
	Rules.pick("wind_temper", 1)
	for q: Array in [["gust", Hit.Kind.GUST, 5.0], ["sweep", Hit.Kind.BLADE, 24.0], ["rift", Hit.Kind.BLADE, 30.0]]:
		await fresh(3.4); h.set_mode(Mage.Mode.ICE); patch(true, -1.6); await cast(q[0]); await wait(0.5); check("правило «как было», ледяной режим, %s: %.0f, холод %.2f" % [q[0], got(q[1]), f.chill], near(got(q[1]), q[2]) and f.chill == 0.0)
	Rules.use("new")
# ------------------------------------------------------------ ураган
func storm() -> WindStorm:
	for q in get_tree().get_nodes_in_group("fields"): if q is WindStorm: return q
	return null
func _hurricane() -> void:
	Kit.slots[0] = "hurricane"
	await fresh(9.0); act = "hurricane"; await wait(0.05); var s := storm(); var r0 := s.radius(); var m0 := h.mana; await wait(1.0); var took := m0 - h.mana; await wait(0.6)
	check("ураган: старт %.0f, радиус %.1f -> %.1f за полторы секунды, ходит со скоростью %.2f" % [100.0 - m0, r0, s.radius(), h.casting.walk()], near(m0, 100.0 - Balance.HURRICANE_COST, 1.2) and near(r0, 2.0, 0.15) and near(s.radius(), 4.5, 0.01))
	check("за секунду съел %.1f маны, %.1f из них вернулось само" % [took + Balance.MANA_REGEN, Balance.MANA_REGEN], near(took + Balance.MANA_REGEN, Balance.HURRICANE_DRAIN, 0.6)); act = ""; await wait(0.1); check("отпустил: бури нет", storm() == null)
	await fresh(1.8); var from := f.global_position - h.global_position; act = "hurricane"; await wait(1.5); var turned_ := rad_to_deg(absf(from.signed_angle_to(f.global_position - h.global_position, Vector3.UP))); var d := h.global_position.distance_to(f.global_position); var dmg := got(Hit.Kind.VORTEX)
	check("стоящего внутри несёт: прошёл %.0f градусов, от середины %.1f м, урон %.0f" % [turned_, d, dmg], turned_ > 60.0 and d < 4.0 and near(dmg, 12.0, 2.1) and own == 0.0)
	act = ""; await wait(0.7); var flew := h.global_position.distance_to(f.global_position) - d
	check("отпустил: отшвырнуло ещё на %.1f м, урон броска %.0f" % [flew, got(Hit.Kind.GUST)], flew > 2.0 and near(got(Hit.Kind.GUST), Balance.HURRICANE_SLAP))
	# слабый удар не сбивает, сильный гасит без броска
	for q: Array in [["снаряд", 9.0, true], ["волна", 30.0, false]]:
		await fresh(1.8); act = "hurricane"; await wait(0.8); poke(Hit.Kind.BLADE, q[1]); await wait(0.1); var stays := storm() != null; act = ""; await wait(0.4)
		check("%s по магу в урагане: буря %s, бросок %.1f" % [q[0], "стоит" if stays else "погасла", got(Hit.Kind.GUST)], stays == q[2] and (got(Hit.Kind.GUST) > 0.0) == q[2])
	await fresh(1.8); act = "hurricane"; await wait(0.7); h.dash_charges = 2.0; h._buf.dash = 0.1; await wait(0.05); act = ""; await wait(0.25)
	check("рывок из урагана отпускает его: бросок %.1f, бури нет" % got(Hit.Kind.GUST), got(Hit.Kind.GUST) > 0.0 and storm() == null); await wait(0.5)
	# снаряды и фаербол
	await fresh(7.0); act = "hurricane"; await wait(0.8); for i in 3: Projectile.spawn(f, Projectile.Kind.BOLT, 0.0, (h.chest() - f.chest()).normalized()); await wait(0.25)
	await wait(0.4); check("мана-снаряды гаснут: мне %.0f" % own, own == 0.0)
	act = ""; await wait(0.8)
	await fresh(7.5); h.global_position = Vector3(0, 0, 2.5); f.global_position = Vector3(0, 0, -5.0); act = "hurricane"; await wait(1.0); var ball := Projectile.spawn(f, Projectile.Kind.FIREBALL, 1.0, (h.chest() - f.chest()).normalized()); var hit_ := [Vector3.INF]; ball.burst.connect(func(at: Vector3, _n: Vector3, _t: Fighter) -> void: hit_[0] = at)
	var near_ := 99.0
	for i in 260:
		await get_tree().physics_frame
		if is_instance_valid(ball): near_ = minf(near_, Field.flat(ball.global_position - h.global_position).length())
	check("фаербол закрутило (ближе %.1f м не подошёл) и вернуло врагу: мне %.0f, ему %.0f, взорвался в %.1f м от него" % [near_, own, got(Hit.Kind.FIREBALL), hit_[0].distance_to(f.chest())], own == 0.0 and got(Hit.Kind.FIREBALL) > 0.0)
	act = ""; await wait(0.8)
	# стихии
	for mode in [1, 2]:
		await fresh(1.8); h.set_mode(mode as Mage.Mode); act = "hurricane"; await wait(1.5); act = ""; dmg = got(Hit.Kind.VORTEX); var cold := f.chill; var burns_ := f.burn_left > 0.0
		check("режим %d: урон %.0f, горит %s, холод %.2f" % [mode, dmg, burns_, cold], near(dmg, 18.0 if mode == 1 else 12.0, 3.1) and burns_ == (mode == 1) and (cold > 0.3) == (mode == 2)); await wait(0.5)
	for ice: bool in [false, true]:
		await fresh(1.8); patch(ice, 1.0); act = "hurricane"; await wait(0.8); s = storm(); check("захватил %s с земли: жар %.2f, холод %.2f" % ["лёд" if ice else "огонь", s.heat, s.frost], s.cold() if ice else s.hot()); act = ""; await wait(0.5)
	await fresh(3.0); fire_at(-0.5); act = "hurricane"; await wait(0.8); s = storm(); check("столб внутри поджёг ураган: %.2f" % s.heat, s.hot()); act = ""; await wait(0.5)
	# чужой каст тиками не сбит, за колонной тихо
	await fresh(1.8); f._set_act(Mage.Act.CHARGE); act = "hurricane"; await wait(0.1); f._held.fireball = true; await wait(0.6); check("каст врага тики не сбивают: урон %.0f, оглушён %s" % [got(Hit.Kind.VORTEX), f.act == Mage.Act.STAGGER], got(Hit.Kind.VORTEX) > 0.0 and f.act != Mage.Act.STAGGER); act = ""; await wait(0.6)
	await fresh(3.0); h.global_position = Vector3(-4.3, 0, -3.9); f.global_position = Vector3(-7.0, 0, -3.9); act = "hurricane"; await wait(1.4); check("за колонной ураган не достаёт: %.0f" % got(Hit.Kind.VORTEX), got(Hit.Kind.VORTEX) == 0.0); act = ""; await wait(0.5)
	Rules.pick("hurricane_eats", 1); await fresh(7.0); act = "hurricane"; await wait(0.8); Projectile.spawn(f, Projectile.Kind.BOLT, 0.0, (h.chest() - f.chest()).normalized()); await wait(0.6); act = ""
	check("правило «снаряды проходят»: мне %.0f" % own, own > 0.0); Rules.use("new"); await wait(1.8)
	await fresh(1.8); var pal := dummy(h.global_position + Vector3(1.8, 0, 0)); duel.score.watch(pal); duel.score.clear(); act = "hurricane"; await wait(1.0); act = ""; await wait(0.4)
	check("ураган швырнул двоих (%.0f), а в счёте только он: %s, порыв %.0f" % [got(Hit.Kind.GUST), duel.score.words("hurricane"), duel.score.hit.gust], duel.score.words("hurricane") == "1 из 1" and duel.score.hit.gust == 0.0 and got(Hit.Kind.GUST) > 0.0); pal.queue_free(); await wait(0.1)
	check("ураган всё за собой убрал", get_tree().get_nodes_in_group("fields").is_empty() and duel.score.used.hurricane > 0.0); print("    счёт: применил %d, попал %d" % [duel.score.used.hurricane, duel.score.hit.hurricane])
# ------------------------------------------------------------ веер разрезов
## Ещё один боец без рук и без вида: стоит и считает урон.
func dummy(at: Vector3) -> Fighter:
	var d := Fighter.new(); h.get_parent().add_child(d); d.control = true; d.global_position = at; return d
## Стена поперёк двора: считает, сколько ей досталось.
class Slab extends Field:
	var took := 0.0
	func struck(amount: float, _s: Spells.School, _at: Vector3, _who: Fighter) -> void: took += amount
	func _ready() -> void:
		var b := StaticBody3D.new(); b.collision_layer = Combat.LAYER_WORLD; var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(14, 3, 0.5); c.shape = x; b.add_child(c); add_child(b)
func _fan() -> void:
	Kit.slots[0] = "blade_fan"; var full := Balance.BLADE_DAMAGE * 1.5
	await fresh(1.6); duel.score.clear(); act = "blade_fan"; await wait(0.2); var early := blade(); act = ""; await wait(0.15); var m0 := h.mana; await wait(0.3)
	check("веер вплотную: до замаха %.0f, потом урон %.1f, маны ушло %.0f, в счёте %s" % [early, blade(), 100.0 - m0 + Balance.MANA_REGEN * 0.35, duel.score.words("blade_fan")], early == 0.0 and near(blade(), full, 0.1) and near(m0, 100.0 - Balance.BLADE_FAN_COST + 4.4, 1.0) and duel.score.words("blade_fan") == "1 из 1" and own == 0.0)
	for q: Array in [[5.6, 0.0, true, "прямо в 5,6 м"], [7.6, 0.0, false, "прямо в 7,6 м"], [5.0, 34.0, true, "сбоку на 34 градуса"], [5.0, 66.0, false, "сбоку на 66 градусов"], [2.0, 120.0, false, "за спиной"]]:
		await fresh(q[0]); h.global_position = Vector3(0, 0, 2.8); f.global_position = h.global_position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(q[1])) * float(q[0]); turn = h.global_position + Vector3(0, 0, -5) - f.global_position
		for m: Mage in [h, f]: m.reset_physics_interpolation()
		await wait(0.12); await cast("blade_fan"); await wait(0.6); turn = Vector3.ZERO
		check("враг %s: %.1f" % [q[3], blade()], (blade() > 0.0) == q[2] and blade() <= full + 0.1)
	await fresh(5.0); var d := dummy(Vector3(1.9, 0, -1.4)); await cast("blade_fan"); await wait(0.6)
	check("двое в веере: врагу %.1f, второму %.1f" % [blade(), 100.0 - d.hp], blade() >= Balance.BLADE_DAMAGE and d.hp < 100.0 and 100.0 - d.hp <= full + 0.1); d.queue_free()
	for mode in [1, 2]:
		await fresh(2.0); h.set_mode(mode as Mage.Mode); await cast("blade_fan"); await wait(0.6); var cold := 0.35 * Balance.ICED_CHILL * 1.5 * Balance.MODE_STRONG
		check("веер, режим %d: урон %.1f, горит %s, холод %.2f" % [mode, blade(), f.burn_left > 0.0, f.chill], near(blade(), full * Balance.BLADE_LIT + Balance.FAN_DAMAGE if mode == 1 else full, 0.1) and (f.burn_left > 0.0) == (mode == 1) and near(f.chill, cold if mode == 2 else 0.0, 0.06))
	await fresh(5.0); act = "blade_fan"; await wait(0.12); act = ""; poke(Hit.Kind.BOLT, 9.0); await wait(0.7); check("снаряд по замаху сбивает веер: %.0f" % blade(), blade() == 0.0 and h.casting == null)
	await fresh(5.0); await cast("blade_fan"); await wait(0.2); var b := Projectile.spawn(f, Projectile.Kind.BOLT, 0.0, (h.chest() - f.chest()).normalized()); b.global_position = h.chest() + Vector3(0, 0, -1.6); await wait(0.5)
	check("встречный снаряд гасит один разрез, остальные летят: мне %.0f, врагу %.1f" % [own, blade()], own == 0.0 and blade() >= Balance.BLADE_DAMAGE)
	await fresh(5.0); var wall := Slab.new(); wall.place(f, "", Vector3(0, 0, 1.0)); await wait(0.05); await cast("blade_fan"); await wait(0.6)
	check("пять разрезов в одну стену: ей %.1f, врагу за ней %.0f" % [wall.took, blade()], near(wall.took, full, 0.1) and blade() == 0.0); wall.queue_free()
	await wait(0.4); check("веер всё за собой убрал", get_tree().get_nodes_in_group("projectiles").is_empty())
# ------------------------------------------------------------ шаг ветра
## Герой в точке from, враг в точке at. Шаг идёт туда, куда go. Возвращает, где герой оказался.
var go := Vector2.ZERO
func _leap(from: Vector3, at: Vector3, sec := 0.7) -> Vector3:
	h.global_position = from; f.global_position = at; for m: Mage in [h, f]: m.reset_physics_interpolation()
	await wait(0.1); await cast("wind_step", 0.04); await wait(sec); return h.global_position
func _whole() -> bool:
	if not h.visual().visible or h.collision_mask != (Combat.LAYER_WORLD | Combat.LAYER_LOW | Combat.LAYER_BODY) or h.casting != null: print("    не цел: видно %s, маска %d, каст %s, t %.2f" % [h.visual().visible, h.collision_mask, h.casting, h.act_time]); return false
	return true
func _step() -> void:
	Kit.slots[0] = "wind_step"; var hands: Callable = h.brain.does
	h.brain.does = func(it: Intent) -> void: hands.call(it); it.move = go
	# направление нажато только в начале замаха: шаг его запомнил
	await fresh(5.0); go = Vector2(1, 0); h.global_position = Vector3(-4, 0, 2); f.global_position = Vector3(0, 0, -6); var from := h.global_position; act = "wind_step"; await wait(0.05); act = ""; go = Vector2.ZERO; await wait(0.03); var m0 := h.mana; await wait(0.12); var hidden := not h.visual().visible; await wait(0.3)
	check("шаг ветра: пронёс на %.1f м туда, куда шёл, маны ушло %.0f, рывков осталось %.0f, в полёте тела не видно %s" % [h.global_position.distance_to(from), 101.0 - m0, h.dash_charges, hidden], near(h.global_position.x - from.x, 8.0, 0.4) and near(m0, 101.0 - Balance.WIND_STEP_COST, 1.0) and h.dash_charges == 2.0 and hidden and _whole())
	await fresh(9.0); var at := await _leap(Vector3(0, 0, 6), Vector3(0, 0, -7)); check("стоял на месте: понесло туда, куда смотрел, %s" % at, near(at.z, -2.0, 0.4) and near(at.x, 0.0, 0.2))
	Rules.pick("wind_step_way", 1); go = Vector2(1, 0); await fresh(9.0); at = await _leap(Vector3(0, 0, 6), Vector3(0, 0, -7), 0.35); check("правило «куда целишься»: %s" % at, at.z < -1.0); Rules.use("new")
	go = Vector2(0, -1); await fresh(5.0); duel.score.clear(); at = await _leap(Vector3(0, 0, 4), Vector3(0.3, 0, 0), 0.38); var side := f.global_position.x - 0.3; var slid := absf(f.global_position.z)
	check("враг на пути: урон %.0f, отлетел вбок на %.1f м, вдоль на %.1f, герой прошёл сквозь (z %.1f), в счёте %s" % [got(Hit.Kind.GUST), side, slid, at.z, duel.score.words("wind_step")], near(got(Hit.Kind.GUST), 6.0, 0.1) and side > 1.0 and slid < 0.4 and at.z < -2.8 and own == 0.0 and duel.score.words("wind_step") == "1 из 1" and _whole())
	for q: Array in [[Vector3(1.6, 0, 0), "в стороне на 1,6 м"], [Vector3(0, 0, 5.0), "за спиной"]]:
		await fresh(5.0); await _leap(Vector3(0, 0, 4), q[0], 0.4); check("враг %s цел: %.0f" % [q[1], got(Hit.Kind.GUST)], got(Hit.Kind.GUST) == 0.0)
	await fresh(5.0); var two := dummy(Vector3(-0.4, 0, -1.0)); duel.score.watch(two); duel.score.clear(); await _leap(Vector3(0, 0, 4), Vector3(0.3, 0, 1.0), 0.4)
	check("двое на пути: %.0f и %.0f, разлетелись в стороны %.1f и %.1f, в счёте %s" % [got(Hit.Kind.GUST), 100.0 - two.hp, f.global_position.x, two.global_position.x, duel.score.words("wind_step")], got(Hit.Kind.GUST) == 6.0 and two.hp == 94.0 and f.global_position.x > 1.0 and two.global_position.x < -1.0 and duel.score.words("wind_step") == "1 из 1" and duel.score.hit.gust == 0.0); two.queue_free()
	go = Vector2(0, -1); await fresh(5.0); at = await _leap(Vector3(-5.7, 0, -0.6), Vector3(4, 0, 4), 0.2); check("колонна остановила в %.1f м от своей середины" % at.distance_to(Vector3(-5.7, 0, -3.9)), at.z > -3.9 + 0.9 and at.z < -2.4 and _whole())
	await fresh(5.0); h.bound_left = 1.0; m0 = h.mana; at = await _leap(Vector3(0, 0, 4), Vector3(4, 0, 0), 0.3); check("с примёрзшими ногами нельзя: сдвинулся на %.1f, маны ушло %.0f" % [at.distance_to(Vector3(0, 0, 4)), 100.0 - h.mana], near(at.z, 4.0, 0.1) and h.mana > 99.0)
	await fresh(5.0); h.global_position = Vector3(0, 0, 6); f.global_position = Vector3(4, 0, 0); act = "wind_step"; await wait(0.2); act = ""; go = Vector2.ZERO; poke(Hit.Kind.BOLT, 9.0); await wait(0.3); check("удар по дороге сбивает: урон мне %.0f, остановился на z %.1f" % [own, h.global_position.z], own == 9.0 and h.global_position.z > 0.5 and _whole())
	go = Vector2(0, -1); await fresh(5.0); act = "wind_step"; await wait(0.2); act = ""; poke(Hit.Kind.BLADE, 200.0); await wait(0.1); check("убили по дороге: тело видно, сквозь него можно пройти", h.visual().visible and h.collision_mask == (Combat.LAYER_WORLD | Combat.LAYER_LOW) and not h.alive()); await wait(0.2)
	for mode in [1, 2]:
		await fresh(5.0); h.set_mode(mode as Mage.Mode); await _leap(Vector3(0, 0, 4), Vector3(0.3, 0, 0), 0.4); check("шаг, режим %d: горит %s, холод %.2f" % [mode, f.burn_left > 0.0, f.chill], (f.burn_left > 0.0) == (mode == 1) and near(f.chill, Balance.WIND_STEP_CHILL * Balance.MODE_STRONG if mode == 2 else 0.0, 0.03))
	for ice: bool in [false, true]:
		await fresh(5.0); patch(ice, 2.4); await _leap(Vector3(0, 0, 4), Vector3(0.3, 0, -1.0), 0.4); check("шаг сквозь %s: горит %s, холод %.2f" % ["лёд" if ice else "огонь", f.burn_left > 0.0, f.chill], (f.burn_left > 0.0) == not ice and near(f.chill, Balance.WIND_STEP_CHILL if ice else 0.0, 0.03))
	go = Vector2.ZERO; await fresh(5.0); await wait(1.5); var before := Fx.world.get_child_count(); var kids := h.get_child_count(); await _leap(Vector3(0, 0, 4), Vector3(0.3, 0, 0), 1.6); check("шаг всё за собой убрал: %d, на маге %d" % [Fx.world.get_child_count() - before, h.get_child_count() - kids], Fx.world.get_child_count() <= before and h.get_child_count() == kids)
	h.brain.does = hands
