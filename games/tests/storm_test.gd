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
	for part: String in ["sweep", "rift", "wave"]:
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
