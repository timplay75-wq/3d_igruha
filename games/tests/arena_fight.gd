extends Node3D
## Бои на любой арене без картинки: доходят ли враги до героя, не застревают ли, не лезут ли в лаву и под шипы.
## godot --headless --fixed-fps 60 --path . res://tests/arena_fight.tscn -- map=divide n=4 knights=3 mage=2 school=0 seed=1
## foes=sword:2,shield,heavy,archer:2,mage2-1,mage3-0: любой отряд вместо knights и mage; у мага сила 1..3, через дефис стихия
## hero=ai: за героя дерётся тот же мозг, что у врага (только против одного мага). trace=1: где кто стоял каждую секунду первого боя
var map := "divide"; var n := 4; var many := 3; var lv := 0; var school := 0; var seed_ := 1; var limit := 90.0; var trace := false; var who := "bot"; var rlv := 2
var arena: Place; var hero: Mage; var foe: Mage; var mages: Array[Mage] = []; var crew: Array[Dictionary] = []; var foes := ""; var knights: Array[Knight] = []; var squad := Squad.new(); var bot := CrowdBot.new()
var t := 0.0; var round_ := 0; var res := []; var was := {}; var stuck := {}; var stuck_sum := 0.0; var lava := {}; var inside := 0.0; var where := {}; var pain := {}; var mine := {}; var blind := 0.0; var mage_sum := 0.0; var alive_sum := 0.0; var walked := 0.0
func _ready() -> void:
	Rules.use("new")
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"map": map = kv[1]
			"n": n = int(kv[1])
			"knights": many = int(kv[1])
			"mage": lv = int(kv[1])
			"school": school = int(kv[1])
			"seed": seed_ = int(kv[1])
			"limit": limit = float(kv[1])
			"trace": trace = kv[1] == "1"
			"hero": who = kv[1]
			"rival": rlv = int(kv[1])
			"foes": foes = kv[1]; many = 0; lv = 0
	Engine.physics_ticks_per_second = 60
	seed(seed_)
	arena = Maps.build(map); add_child(arena)
	var air := Node3D.new(); add_child(air); Fx.world = air
	hero = _body(Mage.new()) as Mage; hero.is_player = true; hero.name = "Герой"
	if lv > 0: _mage(lv, school)
	for q in foes.split(",", false):
		var kv := q.split(":"); var what := kv[0].split("-")
		for i in (int(kv[1]) if kv.size() > 1 else 1):
			if what[0].begins_with("mage"): _mage(int(what[0].right(1)), int(what[1]) if what.size() > 1 else 0)
			else:
				var k := Foes.make(what[0]); add_child(k); k.name = "%s%d" % [what[0], knights.size() + 1]; knights.append(k)
				var b := k.brain as KnightBrain; b.covers = arena.covers; b.view = func(p: Vector3) -> float: return CameraRig.beyond(hero.global_position, p)
			crew.append(Roster.one("mage" if what[0].begins_with("mage") else what[0]))
	if foes != "": crew.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.kind == "mage" and b.kind != "mage")
	if who == "ai":
		var hb := AIBrain.new(); hero.set_brain(hb); hb.covers = arena.covers; hb.fight(foe, AILevel.get_level(rlv, AILevel.School.FIRE))
	else: hero.set_brain(bot); bot.sips = true; bot.covers = arena.covers
	for i in many:
		var k := _body(Knight.new()) as Knight; k.name = "Рыцарь%d" % (i + 1); knights.append(k)
		var b := KnightBrain.new(); k.set_brain(b); b.covers = arena.covers; b.view = func(p: Vector3) -> float: return CameraRig.beyond(hero.global_position, p)
	for f in _foes(): f.hurt.connect(func(h: Hit, d: float) -> void: _note(pain, h, d))
	hero.hurt.connect(func(h: Hit, d: float) -> void: _note(mine, h, d))
	add_child(squad); bot.foes = _foes()
	await get_tree().physics_frame
	_start()
func _foes() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for m in mages: out.append(m)
	for k in knights: out.append(k)
	return out
func _mage(level: int, element: int) -> void:
	var m := _body(Mage.new()) as Mage; mages.append(m); m.name = "Маг" if mages.size() == 1 else "Маг%d" % mages.size()
	var ab := AIBrain.new(); m.set_brain(ab); ab.covers = arena.covers; ab.view = func(p: Vector3) -> float: return CameraRig.beyond(hero.global_position, p)
	ab.fight(hero, AILevel.get_level(level, element as AILevel.School))
	foe = mages[0]
func _note(to: Dictionary, h: Hit, d: float) -> void:
	var q := "%s" % Hit.Kind.keys()[h.kind] if h.source else "арена %s" % Hit.Kind.keys()[h.kind]
	to[q] = to.get(q, 0.0) + d
func _body(f: Fighter) -> Fighter:
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = Balance.BODY_RADIUS; s.height = 1.8; c.shape = s; c.position.y = 0.92; f.add_child(c); add_child(f); return f
func _start() -> void:
	t = 0.0; round_ += 1; was.clear()
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]: for x in get_tree().get_nodes_in_group(g): x.queue_free()
	arena.restart()
	hero.reset(arena.hero_at, arena.foe_at); hero.control = true
	if who == "ai": (hero.brain as AIBrain).restart()
	var all := _foes(); var at := arena.places(all.size()) if crew.is_empty() else arena.posts(crew)
	for i in all.size(): all[i].reset(at[i] if not at.is_empty() else Squad.start_at(i, all.size(), arena.hero_at, 8.4), arena.hero_at); all[i].control = true
	for m in mages: (m.brain as AIBrain).restart()
	squad.gather(knights.duplicate(), hero, mages)
func _physics_process(dt: float) -> void:
	if round_ == 0: return
	t += dt
	var tick := Engine.get_physics_frames() % 30 == 0
	var b := arena as BuiltArena
	for f: Fighter in _foes() + ([hero] as Array[Fighter]):
		if not f.alive(): continue
		if b:
			if b.heat(f.global_position) < 0.0: lava[f.name] = lava.get(f.name, 0.0) + dt
			if b.space(f.global_position) < 0.1: inside += dt; _spot("в камне", f)
		if f == hero: continue
		alive_sum += dt; walked += f.velocity.length() * dt
		if f is Mage: mage_sum += dt; blind += dt if Combat.wall_between(f, f.chest(), hero.chest()) else 0.0
		if not tick: continue
		if not was.has(f): was[f] = []
		var h: Array = was[f]; h.append(f.global_position)
		if h.size() > 7: h.pop_front()
		# три секунды топчется на месте, хотя герой далеко или за стеной
		if h.size() == 7 and h[0].distance_to(h[6]) < 0.6 and h[0].distance_to(h[3]) < 0.6 and (f.global_position.distance_to(hero.global_position) > (6.0 if f is Knight and Squad.head(f as Knight).role != KnightBrain.Role.PRESS else 3.5) and f is Knight or f is Mage and Combat.wall_between(f, f.chest(), hero.chest())):
			stuck[f.name] = stuck.get(f.name, 0.0) + 0.5; stuck_sum += 0.5; _spot("стоит", f)
	if trace and round_ == 1 and Engine.get_physics_frames() % 60 == 0: print("%4.0f герой %d (%.1f %.1f) | " % [t, hero.hp, hero.global_position.x, hero.global_position.z], " | ".join(_foes().map(func(f: Fighter) -> String: return "%s %d (%.1f %.1f)%s" % [f.name, f.hp, f.global_position.x, f.global_position.z, "" if not f is Knight else " " + KnightBrain.Role.keys()[Squad.head(f as Knight).role]])))
	var left := _foes().filter(func(f: Fighter) -> bool: return f.alive()).size()
	if hero.alive() and left > 0 and t < limit: return
	res.append([hero.alive() and left == 0, t, hero.hp, left])
	if t >= limit: print("  не кончился: герой %d (%.1f %.1f), живы: %s" % [hero.hp, hero.global_position.x, hero.global_position.z, ", ".join(_foes().filter(func(f: Fighter) -> bool: return f.alive()).map(func(f: Fighter) -> String: return "%s %d (%.1f %.1f)" % [f.name, f.hp, f.global_position.x, f.global_position.z]))])
	if round_ < n: _start(); return
	var wins := res.filter(func(r: Array) -> bool: return r[0]).size(); var time := 0.0; var late := 0
	for r: Array in res: time += r[1]; late += int(r[1] >= limit)
	print("ИТОГ %s: %s: герой победил %d из %d, бой %.0f с, не кончилось %d | стояли без толку %.1f с (%.1f%%) | в лаве %s | в камне %.1f с%s" % [map, foes if foes != "" else "рыцарей %d маг %d" % [many, lv], wins, n, time / n, late, stuck_sum, 100.0 * stuck_sum / maxf(1.0, alive_sum), _nice(lava), inside, " | маг не видел героя %.0f%%" % (100.0 * blind / maxf(1.0, mage_sum)) if foe else ""])
	var bad := where.keys(); bad.sort_custom(func(x: String, y: String) -> bool: return where[x] > where[y])
	print("  места: ", ", ".join(bad.slice(0, 6).map(func(k: String) -> String: return "%s ×%d" % [k, where[k]])))
	print("  враги получили ", _nice(pain), "\n  герой получил ", _nice(mine))
	get_tree().quit()
func _nice(d: Dictionary) -> String: return ", ".join(d.keys().map(func(k: Variant) -> String: return "%s %.1f" % [k, d[k]])) if not d.is_empty() else "нет"
func _spot(what: String, f: Fighter) -> void:
	var k := "%s %s (%d, %d)" % [f.name, what, roundi(f.global_position.x), roundi(f.global_position.z)]; where[k] = where.get(k, 0) + 1
