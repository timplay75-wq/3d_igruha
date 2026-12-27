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
	if part in ["", "shield"]: await _shield()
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
func _shield() -> void:
	call_out("shield"); var sk := k as ShieldKnight; var held := [0, 0]
	sk.blocked.connect(func(_h: Hit) -> void: held[0] += 1); sk.opened.connect(func(_h: Hit) -> void: held[1] += 1)
	await place(4.0); var n := 0
	while k.alive() and n < 30: shoot(Projectile.Kind.BOLT); n += 1; await wait(0.35)
	check("щит держит снаряды спереди: их надо %d, в щит пришлось %d" % [n, held[0]], n == 17 and held[0] == n)
	await place(4.0); k.set_brain(Brain.new()); k.yaw = PI; await wait(0.02); n = 0
	while k.alive() and n < 30: shoot(Projectile.Kind.BOLT); n += 1; k.yaw = PI; k._push = Vector3.ZERO; await wait(0.35)
	check("в спину %d" % n, n == 5)
	call_out("shield"); sk = k as ShieldKnight
	await place(1.3); act = "punch"; await wait(0.9); act = ""; check("три кулака в щит: урон %.1f, стоит %s" % [pain, k.act == A.NONE], pain < 2.5 and pain > 0.5 and k.act == A.NONE)
	await place(5.0); shoot(Projectile.Kind.FIREBALL, 1.0); await wait(0.8); var first := pain; var was := sk.flung(); shoot(Projectile.Kind.BOLT); await wait(0.4)
	check("полный фаербол отбрасывает щит: урон %.0f, следом снаряд ещё %.0f" % [first, pain - first], was and near(first, 36.0, 1.5) and pain - first > 8.9)
	await place(5.0); k.take_hit(Hit.make(Hit.Kind.GUST, 0.0, h, h.chest())); await wait(0.1); was = sk.flung(); await wait(1.7); pain = 0.0; shoot(Projectile.Kind.BOLT); await wait(0.4); check("щит отбросило, через полторы секунды он снова перед ним: снаряд %.1f" % pain, was and near(pain, 2.7, 0.1))
	await place(4.0); shoot(Projectile.Kind.FIREBALL, 0.25); await wait(0.6); check("слабый фаербол щит держит: урон %.0f, горит %s" % [pain, k.burn_left > 0.0], pain < 12.0 and not sk.flung() and k.burn_left <= 0.0)
	await place(3.0); h._blow(); await wait(0.3); check("порыв отбрасывает щит", sk.flung())
	await place(4.0); h.mana = 100.0; shoot(Projectile.Kind.DRILL, 1.0); await wait(0.4); check("сверло отбрасывает щит: урон %.0f" % pain, sk.flung() and pain > 10.0)
	await place(3.0); act = "flame"; await wait(1.3); act = ""; await wait(0.1); var fire := pain; var lit := k.burn_left > 0.0
	k.set_brain(Brain.new()); await place(3.0); k.yaw = PI; act = "flame"; await wait(1.3); act = ""; await wait(0.1)
	check("огнемёт в щит %.0f и не поджёг, в спину %.0f" % [fire, pain], fire > 2.0 and fire < pain * 0.45 and not lit and k.burn_left > 0.0)
	call_out("shield"); sk = k as ShieldKnight
	await place(4.5); var pil := FirePillar.spawn(h, Vector3(0, 0, -2)); pil.age = Balance.PILLAR_DELAY - 0.1; await wait(0.3); check("столб под ногами щит не держит: %.0f" % pain, pain > 15.0)
	var gone: bool = await swing_and("swing", 0.15, func() -> void: shoot(Projectile.Kind.BOLT)); check("на взмахе он открыт: снаряд сбивает %s, урон %.0f" % [gone, pain], gone and near(pain, 9.0))
	gone = await swing_and("lunge", 0.2, func() -> void: shoot(Projectile.Kind.BOLT), 4.0); check("рывок за щитом снарядом не сбить: ему %.1f, мне %.0f" % [pain, own], not gone and near(pain, 2.7, 0.1) and near(own, 12.0))
	await place(1.7); act = "fireball"; await wait(0.3); var from := h.global_position; await strike("bash"); await wait(0.45); act = ""; var cast := h.act; await wait(0.6)
	check("удар щитом: урон %.0f, отбросил на %.1f м, каст сбит %s" % [own, from.distance_to(h.global_position), cast != Mage.Act.CHARGE], near(own, 8.0) and from.distance_to(h.global_position) > 0.8 and cast == Mage.Act.STAGGER)
	await place(1.8); h.global_position = k.global_position + Vector3(1.6, 0, -0.9); await wait(0.1); pain = 0.0; shoot(Projectile.Kind.BOLT); await wait(0.15); var flank := pain; await wait(0.9); pain = 0.0; shoot(Projectile.Kind.BOLT); await wait(0.3)
	check("забежал сбоку: снаряд %.0f, через секунду он повернулся, %.1f" % [flank, pain], near(flank, 9.0) and near(pain, 2.7, 0.1))
