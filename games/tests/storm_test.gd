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
	for part: String in ["sweep", "rift", "wave", "temper"]:
		if only.is_empty() or part in only: await call("_" + part)
	finish()
## Удар по мне посреди моего каста.
func poke(kind: Hit.Kind, dmg: float, stagger := 0.0) -> void:
	var x := Hit.make(kind, dmg, f, h.chest()); x.stagger = stagger; h.take_hit(x)
# ------------------------------------------------------------ взмах
func _sweep() -> void:
	await fresh(3.5); var at := [h.clock, -1.0]; var note := func(_g: Array[Fighter], _l: bool) -> void: at[1] = h.clock - at[0]
	h.swept.connect(note); await cast("sweep"); await wait(0.48); var busy := h.act == Mage.Act.SWEEP; await wait(0.1)
	check("взмах бьёт через %.2f с, руки свободны через 0,6: %s, урон %.0f" % [at[1], h.act == Mage.Act.NONE, blade()], near(at[1], 0.24, 0.03) and busy and h.act == Mage.Act.NONE and near(blade(), Balance.SWEEP_DAMAGE))
	for q: Array in [["мана-снаряд", Hit.Kind.BOLT, 9.0, 0.0, true], ["кулак", Hit.Kind.PUNCH, 4.0, 0.2, true], ["сильный удар", Hit.Kind.BLADE, 16.0, 0.0, false], ["порыв", Hit.Kind.GUST, 5.0, 0.22, false], ["третий кулак", Hit.Kind.PUNCH, 4.0, 0.32, false]]:
		await fresh(3.5); act = "sweep"; await wait(0.12); act = ""; poke(q[1], q[2], q[3]); await wait(0.6)
		check("%s по замаху: взмах %s, урон врагу %.0f" % [q[0], "прошёл" if blade() > 0.0 else "сбит", blade()], (blade() > 0.0) == q[4] and own > 0.0)
	await fresh(3.5); h.shield = true; h.mana = 38.0; act = "sweep"; await wait(0.12); act = ""; poke(Hit.Kind.BOLT, 9.0); await wait(0.6)
	check("щит сломали последним снарядом, взмах сбит: %.0f" % blade(), blade() == 0.0 and not h.shield)
	Rules.pick("sweep_pace", 1); await fresh(3.5); act = "sweep"; await wait(0.12); act = ""; poke(Hit.Kind.BOLT, 9.0); await wait(0.8); var knocked := blade()
	await fresh(3.5); await cast("sweep"); await wait(0.8)
	check("правило «как было»: снаряд сбил (%.0f), а целый взмах бьёт на %.0f" % [knocked, blade()], knocked == 0.0 and near(blade(), 30.0))
	Rules.pick("sweep_pace", 2); await fresh(3.5); at[0] = h.clock; await cast("sweep"); await wait(0.5)
	check("правило «ещё быстрее»: через %.2f с, урон %.0f" % [at[1], blade()], near(at[1], 0.16, 0.03) and near(blade(), 20.0)); Rules.use("new"); h.swept.disconnect(note)
# ------------------------------------------------------------ рассечение
func _rift() -> void:
	for look in 2:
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
