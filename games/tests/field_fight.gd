extends Node3D
## Бои без картинки, где важно, кто куда встаёт: сколько враги стоят в огне и на льду, сами ли туда зашли, как бьют по своим.
## godot --headless --fixed-fps 60 --path . res://tests/field_fight.tscn -- n=6 foes=mage:3:2,heavy,sword,archer hero=3:2 seed=1 map=arena
## Маг в foes: сила и стихия. hero: то же, за героя играет голова мага. kit=0 прежние наборы, 1 случайные. Любая строка правил тоже можно: kn_reads=1
const Z := ["огонь", "лёд"]
var n := 6; var limit := 90.0; var seed_ := 1; var kits := 1; var who := "mage:3:2,heavy,sword,archer"; var me := "3:2"; var map := "arena"; var hero_kit := ""; var foe_kit := ""; var say := false; var tough := false
var place: Place; var hero: Mage; var team: Array[Fighter] = []; var squad := Squad.new(); var t := 0.0; var round_ := 0
var sort := {}; var was := {}; var got := {}; var res := []; var alive_for := {}; var used := {}; var landed := {}; var counters := {}
func _ready() -> void:
	Rules.use("new"); Fx.world = self
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"n": n = int(kv[1])
			"seed": seed_ = int(kv[1])
			"foes": who = kv[1]
			"hero": me = kv[1]
			"kit": kits = int(kv[1])
			"hk": hero_kit = kv[1]           # набор героя: bolt,fireball,...
			"fk": foe_kit = kv[1]
			"map": map = kv[1]
			"limit": limit = float(kv[1])
			"tough": tough = kv[1] == "1"     # герой не умирает: видно, как они ведут себя в долгом бою
			"say": say = kv[1] == "1"
			_: if Rules.chosen.has(kv[0]): Rules.pick(kv[0], int(kv[1]))
	Engine.physics_ticks_per_second = 60
	seed(seed_)
	place = Maps.build(map); add_child(place)
	hero = _body(Mage.new()) as Mage; hero.is_player = true; hero.set_brain(AIBrain.new())
	for w in who.split(","):
		var q := w.split(":")
		var f: Fighter = _body(Mage.new()) if q[0] == "mage" else Foes.make(q[0])
		if f is Mage: f.set_brain(AIBrain.new())
		else: add_child(f)
		team.append(f); sort[f] = "маг" if f is Mage else q[0]
	add_child(squad)
	for f: Fighter in team + [hero]:
		f.hurt.connect(func(h: Hit, d: float) -> void:
			var side := "сам" if h.source == f else ("свой маг " + (Hit.Kind.keys()[h.kind] as String).to_lower() if h.source is Mage else "свои мечи") if h.source and not f.against(h.source) else "враг"
			_add("%s: %s" % [sort.get(f, "герой"), side], d)
			if h.ground: _add("%s: от земли" % sort.get(f, "герой"), d))
	for m: Mage in team.filter(func(f: Fighter) -> bool: return f is Mage) + [hero]:
		var s := Score.new(m); used[m] = s
		for f: Fighter in team + [hero]: if f != m: s.watch(f)
	await get_tree().physics_frame
	_start()
func _add(k: String, v: float) -> void: got[k] = got.get(k, 0.0) + v
func _body(f: Fighter) -> Fighter:
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = f.hit_radius(); s.height = 1.8; c.shape = s; c.position.y = 0.92; f.add_child(c); add_child(f); return f
func _level(q: Array, kit: String) -> AILevel:
	var l := AILevel.get_level(int(q[0]), int(q[1]) as AILevel.School)
	if "kit" in l:
		if kit != "": (l.get("kit") as Array).assign(kit.split(","))
		elif kits > 0: l.set("kit", (load("res://scripts/mage/spellbook.gd") as GDScript).deal(l.school, l.rank))
	return l
func _start() -> void:
	t = 0.0; round_ += 1; was.clear()
	for g: String in ["projectiles", "pillars", "vortexes", "rifts", "fields"]: for x in get_tree().get_nodes_in_group(g): x.remove_from_group(g); x.queue_free()
	var mages: Array[Mage] = []; var men: Array[Knight] = []
	hero.reset(place.hero_at, place.foe_at); hero.control = true; hero.endless_hp = tough
	(hero.brain as AIBrain).covers = place.covers
	(hero.brain as AIBrain).fight(team[0] as Mage if team[0] is Mage else null, _level(Array(me.split(":")), hero_kit)) if team[0] is Mage else null
	var i := 0
	for w in who.split(","):
		var q := w.split(":"); var f := team[i]
		if f is Mage:
			f.reset(place.foe_at + Vector3(-3.0 * mages.size(), 0, -1.5), place.hero_at)
			var b := f.brain as AIBrain; b.covers = place.covers; b.fight(hero, _level([q[1], q[2]], foe_kit)); b.restart(); mages.append(f as Mage)
			f.mercy = Balance.FOE_MATES if who.count("mage") > 1 else 1.0
		else:
			f.reset(Squad.start_at(men.size(), who.split(",").size(), place.hero_at, 8.4), place.hero_at); (f.brain as KnightBrain).covers = place.covers; men.append(f as Knight)
		f.control = true; i += 1
	squad.gather(men, hero, mages)
	(hero.brain as AIBrain).restart()
	if say: for m in mages: print("бой %d: %s" % [round_, (m.brain as AIBrain).lvl.get("kit")])
## 0 огонь, 1 лёд, -1 нигде. Своё под ногами мага не в счёт, если оно ходит за ним.
func zone(f: Fighter) -> int:
	var p := f.global_position
	for x in get_tree().get_nodes_in_group("pillars"):
		var z := x as FirePillar
		if z.burning() and Field.gap(p, z.global_position, z.global_position) < z.radius + 0.1: return 0
	for q in Combat.fields(self):
		if q is IceWall or q is Steam or q is RingWave or q is MeteorFall or q.source == f and not q.hot() or q is WindStorm: continue
		if q.covers(p, p, 0.1): 
			if q.hot(): return 0
			if q.cold() and q.danger(p, Vector3.ZERO, 0.1) > 0.3: return 1
	return -1
func _physics_process(dt: float) -> void:
	if round_ == 0: return
	t += dt
	for f in team + ([hero] as Array[Fighter]):
		if not f.alive(): continue
		var k: String = sort.get(f, "герой"); alive_for[k] = alive_for.get(k, 0.0) + dt
		var z := zone(f)
		if z >= 0: _add("%s: стоит, %s" % [k, Z[z]], dt)
		# зашёл своими ногами: не швырнуло, не примёрз, и зона не вспыхнула под ним
		if z >= 0 and was.get(f, -1) < 0 and f._push.length() < 1.5 and f.bound_left <= 0.0 and not f.frozen() and f.velocity.length() > 1.5: _add("%s: зашёл, %s" % [k, Z[z]], 1.0)
		was[f] = z
	# герой дерётся с ближайшим
	if Engine.get_physics_frames() % 30 == 0:
		var near: Fighter = null
		for f in team: if f.alive() and f is Mage and (near == null or f.global_position.distance_to(hero.global_position) < near.global_position.distance_to(hero.global_position)): near = f
		if near and (hero.brain as AIBrain).foe != near: (hero.brain as AIBrain).foe = near as Mage
	var mage_up := team.any(func(f: Fighter) -> bool: return f is Mage and f.alive())
	if hero.alive() and mage_up and t < limit: return
	res.append([hero.alive() and not mage_up, not hero.alive(), t, ((team[0].brain as AIBrain).lvl.get("kit") if team[0] is Mage else [])])
	if round_ < n: _start(); return
	set_physics_process(false); round_ = 0
	var time: float = res.reduce(func(s: float, r: Array) -> float: return s + r[2], 0.0)
	var line := {}
	for m: Mage in used: for r in Score.ROWS: if used[m].used[r[0]] > 0: var k: String = ("герой " if m == hero else "маг ") + r[0]; line[k] = [line.get(k, [0, 0])[0] + int(used[m].used[r[0]]), line.get(k, [0, 0])[1] + int(used[m].hit[r[0]])]
	print("JSON ", JSON.stringify({n = n, won = res.filter(func(r: Array) -> bool: return r[0]).size(), lost = res.filter(func(r: Array) -> bool: return r[1]).size(), time = time, got = got, alive = alive_for, used = line, books = res.map(func(r: Array) -> Array: return [r[1], r[3]])}))
	get_tree().quit()
