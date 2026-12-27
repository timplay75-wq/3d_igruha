extends "res://tests/bench.gd"
## Сильный рыцарь, щитоносец и лучник: чем бьют, что держат, что их сбивает. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/foes_test.tscn -- [part=heavy|shield|arrow|archer|doors]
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
	if part in ["", "doors"]: await _doors()
	if part == "doors": finish(); return
	await open(Kit.FIRE)
	f.set_brain(AIBrain.new()); crew(0, 1); duel.start(); await wait(1.7)
	duel.squad.set_physics_process(false); duel.knights[0].appear(false); duel.set_physics_process(false); duel.set_process(false)
	var hh := Hands.new(); hh.does = func(it: Intent) -> void:
		it.aim = k.chest() + turn; it.ground = k.global_position + turn
		if act != "": it.set(act, true)
	h.set_brain(hh)
	h.hurt.connect(func(_x: Hit, d: float) -> void: own += d)
	if part in ["", "heavy"]: await _heavy()
	if part in ["", "shield"]: await _shield()
	if part in ["", "arrow"]: await _arrow()
	if part in ["", "archer"]: await _archer()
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
## Выстрелить и ждать s секунд с начала выстрела.
func bow(s: float) -> void: await strike("shot"); await wait(s - 0.03)
func arrows() -> Array: return get_tree().get_nodes_in_group("projectiles").filter(func(p: Node) -> bool: return p is Arrow)
func _arrow() -> void:
	call_out("archer"); var a := k as Archer; var last := [null, false, false, false]; var gone: bool
	a.loosed.connect(func(p: Arrow) -> void: last[0] = p; p.burst.connect(func(_at: Vector3, _n: Vector3, _m: Fighter) -> void: last[1] = p.burnt; last[2] = p.snapped; last[3] = p.eaten))
	await place(4.0); var n := 0
	while k.alive() and n < 30: shoot(Projectile.Kind.BOLT); n += 1; await wait(0.35)
	check("лучник: мана-снарядов %d" % n, n == 4)
	await place(8.0); await bow(1.05); var early := own; await wait(0.6); check("стрела: до выстрела %.0f, попала на %.0f" % [early, own], early == 0.0 and near(own, 14.0))
	await place(8.0); h.global_position.x = 0.0; await bow(0.95); h.global_position.x = 1.4; await wait(0.8); check("отошёл, когда линия побелела: %.0f" % own, own == 0.0)
	await place(8.0); act = "fireball"; await bow(1.6); act = ""; check("сбивает каст: %.0f" % own, h.act == Mage.Act.STAGGER or own > 13.0 and h.charge < 0.5)
	await place(8.0); h.shield = true; h.mana = 100.0; await bow(1.7); check("мана-щит держит: здоровье %.0f, маны ушло %.0f" % [h.hp, 100.0 - h.mana], own == 0.0 and h.shield and h.mana < 88.0)
	gone = await swing_and("shot", 0.6, func() -> void: shoot(Projectile.Kind.BOLT), 6.0); check("снаряд сбивает выстрел: мне %.0f" % own, gone and own == 0.0)
	for c: Array in [["мана-снаряд", Projectile.Kind.BOLT, 0.0, 0.0], ["фаербол", Projectile.Kind.FIREBALL, 0.5, 1.0], ["разрез", Projectile.Kind.BLADE, 0.0, 1.0], ["волна", Projectile.Kind.WAVE, 0.0, 1.0], ["сверло", Projectile.Kind.DRILL, 1.0, 1.0]]:
		await place(6.0 if c[1] == Projectile.Kind.BLADE else 9.0); await bow(1.12); var mine := shoot(c[1], c[2]); last[1] = false; last[2] = false; await wait(1.0)
		check("%s встретил стрелу: мне %.0f, лучнику %.0f" % [c[0], own, pain], own == 0.0 and (last[1] or last[2]) and (pain > 0.0) == (c[3] > 0.0) and not is_instance_valid(mine))
	await place(8.0); fire_at(2.0); await bow(1.8); check("горящая земля сжигает: мне %.0f" % own, own == 0.0 and last[1])
	await place(7.0); act = "flame"; h.mana = 100.0; await bow(1.7); act = ""; check("струя огнемёта сжигает: мне %.0f" % own, own == 0.0 and last[1])
	await place(6.0); await bow(1.16); h._blow(); await wait(0.7); check("порыв разворачивает: мне %.0f, лучнику %.0f" % [own, pain], own == 0.0 and pain > 13.0)
	await place(8.0); var v := Vortex.spawn(h, Vector3.RIGHT); v.global_position = Vector3(0, 0, 2.0); v.vel = Vector3.ZERO; var left := v.life; await bow(1.7); check("вихрь подхватывает: мне %.0f" % own, own == 0.0 and last[3] and v.life > left - 1.9)
	var c0: Vector3 = duel.arena.covers[0]; var post := Vector3(c0.x, 0, c0.z); var way := -post.normalized()
	await place(4.0); h.global_position = post - way * (c0.y + 1.0); k.reset(post + way * (c0.y + 1.5), post); await bow(1.7); check("за колонной не достать: %.0f" % own, own == 0.0)
	await place(8.0); q.reset(Vector3(0, 0, 1.0), Vector3.ZERO); await bow(1.7); check("свой на пути ловит стрелу: ему %.0f, мне %.0f" % [q.hp_max - q.hp, own], near(q.hp_max - q.hp, 14.0) and own == 0.0)
	Balance.KNIGHT_HITS_OWN = false; await place(8.0); q.reset(Vector3(0, 0, 1.0), Vector3.ZERO); await bow(1.7); check("правило «не задевает своих»: ему %.0f, мне %.0f" % [q.hp_max - q.hp, own], q.hp == q.hp_max and near(own, 14.0)); Balance.KNIGHT_HITS_OWN = true
func _archer() -> void:
	# живой лучник против стоящего героя
	var team: Array[Knight] = []; for x: Knight in [k, q]: if x: x.appear(false); x.queue_free()
	k = null; q = null; h.set_brain(Brain.new()); h.endless_hp = true
	for i in 3: var x := Foes.make("archer"); duel.add_child(x); Squad.head(x).covers = duel.arena.covers; Squad.head(x).view = duel.camera.outside; team.append(x)
	var sq := Squad.new(); add_child(sq); var fired := []; var most := 0
	for x in team: sq.count(x); (x as Archer).loosed.connect(func(p: Arrow) -> void: fired.append([duel.time, x, duel.camera.outside(x.global_position), p]))
	h.reset(Vector3(0, 0, 3), Vector3(0, 0, -5)); h.control = true
	for i in 3: team[i].reset(Vector3(-4.0 + 4.0 * i, 0, -5), h.global_position); team[i].control = true
	sq.gather(team, h, []); duel.set_process(true); var hits_ := 0; h.hurt.connect(func(x: Hit, _d: float) -> void: if x.kind == Hit.Kind.ARROW: hits.arrow = hits.get("arrow", 0) + 1)
	for i in 150: await wait(0.1); most = maxi(most, team.filter(func(x: Knight) -> bool: return x.winding()).size())
	hits_ = hits.get("arrow", 0); var gap := 9.0; for i in range(1, fired.size()): gap = minf(gap, fired[i][0] - fired[i - 1][0])
	check("трое за 15 с: выстрелов %d, попали %d, целились разом %d, промежуток %.2f" % [fired.size(), hits_, most, gap], fired.size() >= 9 and hits_ >= fired.size() * 0.6 and most == 2)
	check("в итогах боя: %s" % sq.line(), hits_ > 0 and sq.tally.get("стрела попал", 0) == hits_)
	var out_ := 0.0; for x: Array in fired: out_ = maxf(out_, x[2])
	check("стреляют только с экрана: дальше всего за краем %.2f м" % out_, out_ < 0.6)
	check("держатся в %s м" % [team.map(func(x: Knight) -> String: return "%.1f" % x.global_position.distance_to(h.global_position))], team.all(func(x: Knight) -> bool: var d := x.global_position.distance_to(h.global_position); return d > Balance.ARCHER_NEAR and d < 10.5))
	for i in [1, 2]: team[i].reset(Vector3(12 * (i * 2 - 3), 0, 0), Vector3.ZERO); team[i].control = false; team[i].appear(false)
	team[0].reset(h.global_position + Vector3(0, 0, -2.5), h.global_position); sq.gather([team[0]], h, []); await wait(2.2)
	check("вплотную отбежал на %.1f м" % team[0].global_position.distance_to(h.global_position), team[0].global_position.distance_to(h.global_position) > 5.5)
	team[0].reset(Vector3(0, 0, 11.5), h.global_position); h.reset(Vector3(0, 0, 0.5), Vector3(0, 0, -5)); fired.clear(); await wait(6.0)
	check("за нижним краем экрана не стреляет, выходит на вид: выстрелов %d, за краем на %.1f" % [fired.size(), duel.camera.outside(team[0].global_position)], fired.size() > 0 and fired.all(func(x: Array) -> bool: return x[2] <= 0.4))
	h.endless_hp = false
## Аванпост: из-под крыши лучник не стреляет, а выходит на порог; в зале воюет как везде; щитоносец проходит в дверь.
func _doors() -> void:
	Rules.use("new")
	var fx := Node3D.new(); add_child(fx); Fx.world = fx
	var o := Maps.build("outpost") as Outpost; add_child(o)
	var hero := Mage.new(); hero.is_player = true; hero.endless_hp = true; add_child(hero); hero.set_brain(Brain.new()); o.hero = hero
	var a := Foes.make("archer"); var s := Foes.make("shield"); var sq := Squad.new(); add_child(sq); var team: Array[Knight] = [a, s]; var fired := []
	for x in team: add_child(x); Squad.head(x).covers = o.covers; x.appear(true)
	(a as Archer).loosed.connect(func(_p: Arrow) -> void: fired.append([o.hidden(a.global_position), a.global_position, a.global_position.distance_to(hero.global_position)]))
	var set_out := func(at: Vector3, archer_at: Vector3, shield_at: Vector3) -> void:
		fired.clear(); hero.reset(at, archer_at); a.reset(archer_at, at); s.reset(shield_at, at)
		for x: Fighter in [hero, a, s]: x.control = true
		sq.gather(team, hero, [])
	for i in 3: await get_tree().physics_frame
	set_out.call(Vector3(1.0, 0, 6), Vector3(0, 0, -6), Vector3(0.5, 0, -3)); await wait(11.0)
	check("из коридора вышел на вид и стреляет: выстрелов %d, из-под крыши %d" % [fired.size(), fired.filter(func(x: Array) -> bool: return x[0]).size()], fired.size() > 0 and not fired.any(func(x: Array) -> bool: return x[0]))
	check("щитоносец прошёл в дверь к герою: до него %.1f м" % s.global_position.distance_to(hero.global_position), s.global_position.distance_to(hero.global_position) < 3.5)
	set_out.call(Vector3(0, 0, -15), Vector3(7, 0, -21), Vector3(0, 0, -11)); await wait(8.0)
	check("в зале: выстрелов %d с %.1f м" % [fired.size(), fired[0][2] if fired.size() > 0 else 0.0], fired.size() > 0)
	a.reset(Vector3(6, 0, -20), hero.global_position); a.control = true; hero.reset(Vector3(4, 0, -20), a.global_position); sq.gather([a], hero, []); await wait(2.0)
	check("в углу зала от героя убежал на %.1f м" % a.global_position.distance_to(hero.global_position), a.global_position.distance_to(hero.global_position) > 4.0)
	Fx.world = null
	for x: Node in [a, s, sq, hero, o, fx]: x.queue_free()
	await get_tree().physics_frame
