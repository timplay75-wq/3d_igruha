extends "res://tests/bench.gd"
## Сильный рыцарь, щитоносец и лучник: чем бьют, что держат, что их сбивает. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/foes_test.tscn -- [part=heavy|shield|arrow|archer|squad]
const A := Knight.Act
var k: Knight; var q: Knight; var blow := ""; var broken := []; var landed := []; var pain := 0.0; var part := ""
func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
## Поставить против героя одного врага этого вида; второй, с мечом, ждёт в стороне.
func call_out(id: String) -> void:
	for x: Knight in [k, q]: if x: x.appear(false); x.queue_free()
	k = Foes.make(id); q = Foes.make("sword")
	for x: Knight in [k, q]: duel.add_child(x)
	var kh := Hands.new(); kh.does = func(it: Intent) -> void:
		it.aim = h.chest()
		if blow != "": it.set(blow, true)
	k.set_brain(kh); q.set_brain(Brain.new())
	k.hurt.connect(func(_x: Hit, d: float) -> void: pain += d)
	k.blow_broken.connect(func(a: A) -> void: broken.append(a))
	k.blow_landed.connect(func(m: Fighter, a: A) -> void: landed.append([m, a]))
func place(dist: float, at := Vector3(0, 0, -2)) -> void:
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]: for n in get_tree().get_nodes_in_group(g): n.remove_from_group(g); n.queue_free()
	blow = ""; act = ""; turn = Vector3.ZERO
	k.reset(at, at + Vector3(0, 0, 9)); q.reset(Vector3(7, 0, 2), Vector3.ZERO); h.reset(at + Vector3(0, 0, dist), at)
	h.control = true; k.control = true; q.control = true
	await get_tree().physics_frame
	pain = 0.0; own = 0.0; broken.clear(); landed.clear()
func strike(a: String) -> void: blow = a; await wait(0.03); blow = ""
func swing_and(a: String, s: float, does: Callable, dist := 1.7) -> bool:
	await place(dist); await strike(a); await wait(s - 0.03); does.call(); await wait(2.2 - s)
	return broken.size() > 0
func shoot(kind: Projectile.Kind, charge := 0.0) -> Projectile: return Projectile.spawn(h, kind, charge)
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("part="): part = s.substr(5)
	await open(Kit.FIRE)
	f.set_brain(AIBrain.new()); duel.pack = 1; duel.start(0); await wait(1.7)
	duel.squad.set_physics_process(false); duel.knights[0].appear(false); duel.set_physics_process(false); duel.set_process(false)
	var hh := Hands.new(); hh.does = func(it: Intent) -> void:
		it.aim = k.chest() + turn; it.ground = k.global_position + turn
		if act != "": it.set(act, true)
	h.set_brain(hh)
	h.hurt.connect(func(_x: Hit, d: float) -> void: own += d)
	if part in ["", "heavy"]: await _heavy()
	finish()
func _heavy() -> void:
	call_out("heavy")
	await place(4.0); var n := 0
	while k.alive() and n < 30: shoot(Projectile.Kind.BOLT); n += 1; await wait(0.35)
	check("сильный: мана-снарядов %d" % n, n == 12)
	await place(5.0); shoot(Projectile.Kind.FIREBALL, 1.0); await wait(0.8); check("полный фаербол оставляет его в живых: урон %.0f, осталось %.0f" % [pain, k.hp], k.alive() and pain > 40.0)
	for a: Array in [["swing", 22.0], ["chop", 46.0], ["lunge", 22.0]]:
		await place(2.0); await strike(a[0]); await wait(2.2); check("%s: урон %.0f" % [a[0], own], near(own, a[1]))
	await place(2.6); await strike("swing"); await wait(1.4); check("взмах достаёт с 2,6 м: %.0f" % own, near(own, 22.0))
	for a: Array in [["swing", "снаряд", Projectile.Kind.BOLT, 0.0, false], ["lunge", "снаряд", Projectile.Kind.BOLT, 0.0, false], ["swing", "слабый фаербол", Projectile.Kind.FIREBALL, 0.25, true], ["chop", "снаряд", Projectile.Kind.BOLT, 0.0, false]]:
		var gone: bool = await swing_and(a[0], 0.25, func() -> void: shoot(a[2], a[3]))
		check("%s, %s: %s, ему %.0f" % [a[0], a[1], "сбит" if gone else "не сбит", pain], gone == a[4] and pain > 1.0)
	Balance.BRUTE_STEADY = false; check("правило «как всех»: снаряд сбивает взмах", await swing_and("swing", 0.25, func() -> void: shoot(Projectile.Kind.BOLT))); Balance.BRUTE_STEADY = true
	await place(3.0); var z0 := k.global_position.z; h._blow(); await wait(0.9); var went := z0 - k.global_position.z
	call_out("sword"); await place(3.0); z0 = k.global_position.z; h._blow(); await wait(0.9)
	check("порыв двигает его слабее обычного: %.1f м против %.1f" % [went, z0 - k.global_position.z], went > 0.8 and went < (z0 - k.global_position.z) * 0.8)
