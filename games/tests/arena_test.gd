extends Node3D
## Описание арен: места свободны, до всего можно дойти, за край не вытолкнуть, строится быстро. Без картинки.
## godot --headless --fixed-fps 60 --path . res://tests/arena_test.tscn -- map=divide     (без map: все по очереди)
var good := 0; var bad := 0; var only := ""
func check(what: String, ok: bool) -> void:
	if ok: good += 1
	else: bad += 1
	print("  %s   %s" % ["да " if ok else "НЕТ", what])
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("map="): only = s.substr(4)
	Engine.physics_ticks_per_second = 60; Rules.use("new"); seed(7)
	for id: String in Maps.LIST: if only == "" or id == only: await _arena(id)
	if only.begins_with("_"): await _arena(only)
	print("итог: да %d, нет %d" % [good, bad])
	get_tree().quit(1 if bad > 0 else 0)
func _arena(id: String) -> void:
	print(id)
	var was := Time.get_ticks_usec(); var a := Maps.build(id); add_child(a); var ms := (Time.get_ticks_usec() - was) / 1000.0
	check("построена за %.0f мс" % ms, ms < 900.0)
	await get_tree().physics_frame; await get_tree().physics_frame
	var all: Array[Vector3] = [a.hero_at, a.foe_at, a.show_at]
	if a is BuiltArena: all.append_array((a as BuiltArena).spots)
	var poor := all.filter(func(p: Vector3) -> bool: return not a.fits(p))
	check("герой, враг и готовые места на свободной земле%s" % ("" if poor.is_empty() else ", кроме %s" % [poor]), poor.is_empty())
	var b := a as BuiltArena
	if b: await _built(b)
	a.queue_free(); await get_tree().physics_frame
func _built(b: BuiltArena) -> void:
	check("до врага от героя %.1f м" % b.hero_at.distance_to(b.foe_at), b.hero_at.distance_to(b.foe_at) >= 6.0)
	var free := 0; var lost: Array[Vector3] = []; var deadly := 0; var home := b._open(BuiltArena.v2(b.hero_at)); var reach := _flood(b, home)
	for y in b._grid.region.size.y: for x in b._grid.region.size.x:
		var c := Vector2i(x, y)
		if b._grid.is_point_solid(c): continue
		free += 1
		if not reach.has(c): lost.append(BuiltArena.v3(b._grid.get_point_position(c)))
		elif b.heat(BuiltArena.v3(b._grid.get_point_position(c))) < 0.3: deadly += 1
	check("места для боя %.0f м², лавы %.0f м², отрезано %.1f м²%s" % [free * 0.25, deadly * 0.25, lost.size() * 0.25, "" if lost.is_empty() else " у %s" % lost[lost.size() / 2]], lost.size() * 0.25 < 1.5)
	check("готовых мест %d" % b.spots.size(), b.spots.size() >= 6)
	var many := b.places(16); var tight := []; var least := 99.0; var near := []; var far := []; var hot := []; var dry := _flood(b, home, true)
	for i in many.size():
		var p := many[i]
		if not b.fits(p): tight.append(p)
		if p.distance_to(b.hero_at) < 5.0: near.append(p)
		if not dry.has(b._open(BuiltArena.v2(p))): far.append(p)
		if b._dear(BuiltArena.v2(p)) > 1.0: hot.append(p)
		for j in i: least = minf(least, many[j].distance_to(p))
	check("шестнадцати врагам хватает места, ближе %.1f м друг к другу никто не стоит%s" % [least, "" if tight.is_empty() else ", не помещаются %s" % [tight]], tight.is_empty() and least > 1.4)
	check("никто не ближе 5 м к герою%s" % ("" if near.is_empty() else ": %s" % [near]), near.is_empty())
	check("от каждого можно дойти до героя, не ступая в лаву%s" % ("" if far.is_empty() else ", кроме %s" % [far]), far.is_empty())
	check("никто не начинает в ловушке%s" % ("" if hot.is_empty() else ": %s" % [hot]), hot.is_empty() and b._dear(BuiltArena.v2(b.hero_at)) <= 1.0)
	check("у заставки свободно %.1f м" % b.space(b.show_at), b.space(b.show_at) >= 2.0)
	check("огней со светом %d" % b.kit._fires, b.kit._fires <= 6)
	# keep() из любой точки возвращает на землю
	var astray := 0
	for i in 300:
		var p := Vector3(randf_range(b._box.position.x, b._box.end.x), 0, randf_range(b._box.position.y, b._box.end.y))
		if b._read(b._edge, BuiltArena.v2(b.hold(p))) < 0.2: astray += 1
	check("из любой точки арена находит землю, мимо %d из 300" % astray, astray == 0)
	# толчки и рывки: за край и в пропасть не уронить
	var body := Mage.new(); var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = Balance.BODY_RADIUS; s.height = 1.8; c.shape = s; c.position.y = 0.92; body.add_child(c); add_child(body); body.set_brain(Brain.new()); body.endless_hp = true
	var fell := []; var cells := reach.keys(); cells.sort(); var tries := 0
	while tries < 60:
		var at := BuiltArena.v3(b._grid.get_point_position(cells[randi() % cells.size()]))
		if b._read(b._edge, BuiltArena.v2(at)) > 3.0: tries += 1; if tries % 3 != 0: continue
		tries += 1
		body.reset(at, Vector3.ZERO); body.control = true
		var h := Hit.make(Hit.Kind.GUST, 1.0, null, body.chest()); h.push = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 26.0; body.take_hit(h)
		for i in 24: await get_tree().physics_frame
		if b._read(b._edge, BuiltArena.v2(body.global_position)) < 0.15 or b.space(body.global_position) < 0.1: fell.append([at, body.global_position])
	check("сильный толчок не роняет за край%s" % ("" if fell.is_empty() else ": %s" % [fell.slice(0, 3)]), fell.is_empty())
	body.queue_free()
## Куда можно дойти от этой клетки. dry: не ступая в лаву.
func _flood(b: BuiltArena, from: Vector2i, dry := false) -> Dictionary:
	var seen := {from: true}; var line: Array[Vector2i] = [from]
	while not line.is_empty():
		var c: Vector2i = line.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var q := c + d
			if seen.has(q) or not b._grid.is_in_boundsv(q) or b._grid.is_point_solid(q) or dry and b.heat(BuiltArena.v3(b._grid.get_point_position(q))) < 0.2: continue
			seen[q] = true; line.append(q)
	return seen
