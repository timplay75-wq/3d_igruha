extends "res://tests/bench.gd"
## Лёд, снаряды: холод на телах, сосулька, луч, оковы, град, раскол.
## godot --headless --fixed-fps 120 --path . res://tests/ice_shots_test.tscn [-- only=icicle,hail]
var only := PackedStringArray()
var shots := {}                         ## сколько раз герой колдовал каждый скилл

func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func does(what: String) -> bool: return only.is_empty() or only.has(what)
func ice(chill := 0.0, dmg := 0.0, set_up := {}) -> void:
	var x := Hit.make(Hit.Kind.ICE, dmg, h, f.chest()); x.chill = chill; x.breaks_cast = false
	for k: String in set_up: x.set(k, set_up[k])
	f.take_hit(x)
func burn(dmg := 5.0) -> void: var x := Hit.make(Hit.Kind.FIREBALL, dmg, h, f.chest()); x.burns = true; f.take_hit(x)
func frost_on(m: Fighter) -> FrostBody: return m.visual().get_children().filter(func(n: Node) -> bool: return n is FrostBody)[0]
## Сколько частей тела сейчас в инее.
func white(m: Fighter) -> int: return m.visual().find_children("*", "MeshInstance3D", true, false).filter(func(n: MeshInstance3D) -> bool: return n.material_overlay != null).size()
## Наши эффекты, которые ещё не убрались сами.
func litter() -> int: return Fx.world.get_child_count()

func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("only="): only = s.trim_prefix("only=").split(",")
	await open(["icicle", "ice_beam", "shackles", "hail", "shatter"]); Balance.ICE_TRACES = false      # следы проверяет clash_test
	take_hands()
	if does("body"): await _body()
	h.spell_cast.connect(func(id: String) -> void: shots[id] = shots.get(id, 0) + 1)
	if does("icicle"): await _icicle()
	if does("ice_beam"): await _ice_beam()
	if does("shackles"): await _shackles()
	if does("hail"): await _hail()
	if does("shatter"): await _shatter()
	if does("warm"): await _warm()
	finish()

## Показ эффектов под чёрным экраном: молча, в счёт не идёт и за собой всё убирает.
func _warm() -> void:
	print("показ эффектов заранее")
	await fresh(7.0); shots.clear(); var before := litter()
	for id: String in ["icicle", "ice_beam", "shackles", "hail", "shatter"]: h.spell(id).warm()
	await wait(0.1); var loud := duel.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(n: AudioStreamPlayer3D) -> bool: return n.stream.resource_path.get_file().begins_with("hail"))
	for i in 12: await get_tree().process_frame
	for g: String in ["projectiles", "vortexes", "fields"]: for n in get_tree().get_nodes_in_group(g): n.queue_free()
	Fx.clear(); await wait(0.2)
	check("кастов %d, звуков %d, осталось эффектов %d" % [shots.size(), loud.size(), litter() - before], shots.is_empty() and loud.is_empty() and litter() <= before and f.hp == f.hp_max)

## Холод на теле: иней, глыба, поза, лёд на ногах. И всё за собой убирает.
func _body() -> void:
	print("холод на телах")
	await fresh(6.0); await wait(1.5); var before := litter(); var cold := frost_on(f)
	ice(0.6); await wait(0.3); check("озяб: иней лёг на %d частей тела, глыбы нет" % white(f), white(f) > 0 and cold._ice == null)
	await wait(3.5); check("согрелся: инея нет", white(f) == 0 and cold._level == 0.0)
	var walk := Hands.new(); walk.does = func(it: Intent) -> void: it.aim = h.chest(); it.move = Vector2(1, 0)
	f.set_brain(walk); await wait(0.5); ice(1.0); await wait(0.1)
	# кости после всех анимаций видны только в этот миг, поэтому снимаем их по сигналу
	var s := f.visual().skel; var bones: Array[Quaternion] = []; bones.resize(s.get_bone_count())
	s.skeleton_updated.connect(func() -> void: for i in bones.size(): bones[i] = s.get_bone_pose_rotation(i))
	await wait(0.05); var was := bones.duplicate(); await wait(0.5); var now := bones.duplicate(); var most := 0.0
	for i in was.size(): most = maxf(most, was[i].angle_to(now[i]))
	check("замёрз на ходу: глыба стоит, поза замерла (кости ушли на %.3f рад)" % most, cold._ice != null and most < 0.01)
	await wait(Balance.FREEZE_TIME - 0.65 - FrostBody.WARN + 0.1); check("перед концом лёд трещит", cold._ice != null and cold._warned)
	await wait(0.5); check("оттаял: глыбы нет", cold._ice == null and not f.frozen())
	await wait(0.4); was = bones.duplicate(); await wait(0.15); now = bones.duplicate(); most = 0.0
	for i in was.size(): most = maxf(most, was[i].angle_to(now[i]))
	check("и снова двигается (кости ушли на %.3f рад)" % most, most > 0.05); f.set_brain(Brain.new())
	await fresh(6.0); ice(1.0); await wait(0.3); var strong := Hit.make(Hit.Kind.BLADE, 30.0, h, f.chest()); f.take_hit(strong); await wait(0.05)
	check("разбили: глыбы нет сразу", cold._ice == null)
	await fresh(6.0); ice(1.0); await wait(0.3); burn(); await wait(0.05); check("растопили: глыбы нет сразу", cold._ice == null)
	await fresh(6.0); ice(1.0); await wait(0.2); await fresh(6.0); await wait(0.1); check("новый бой: льда на нём не осталось", cold._ice == null and not cold._still.hold)
	ice(0.0, 0.0, {bind = 1.0}); await wait(0.2); check("ноги во льду", cold._feet != null); await wait(1.0); check("лёд с ног осыпался", cold._feet == null)
	await fresh(6.0); ice(1.0); await wait(0.2); f.take_hit(Hit.make(Hit.Kind.BLADE, 900.0, h, f.chest())); await wait(0.1)
	check("убит во льду: глыбы нет, тело падает", not f.alive() and cold._ice == null and not cold._still.hold)
	await wait(3.0); await fresh(6.0); await wait(3.0); check("за собой всё убрал: эффектов было %d, стало %d" % [before, litter()], litter() <= before + 1)

func flying() -> Array: return get_tree().get_nodes_in_group("projectiles")
func vortex_at(at: Vector3) -> Vortex:
	var v := Vortex.spawn(h, Vector3(0, 0, -1)); v.vel = Vector3.ZERO; v.global_position = at; v.set_physics_process(false); return v

## Прячет врага за ближайший камень: герой целит в него, а между ними колонна.
func behind_stone() -> void:
	await fresh(6.0)
	for i in 64:
		var d := Vector3(0, 0, -1).rotated(Vector3.UP, TAU * i / 64.0); var r := Combat.ray(h, h.chest(), h.chest() + d * 6.0)
		if r.is_empty() or h.chest().distance_to(r.position) < 1.5: continue
		f.reset(h.global_position + d * (h.chest().distance_to(r.position) + 2.6), h.global_position)
		if Combat.wall_between(h, h.chest(), f.chest()) and f.global_position.length() < 13.0: break
	await wait(0.1)
## Рыцарь, который просто стоит.
func dummy(at: Vector3) -> Knight:
	var k := man(); k.appear(true); k.reset(at, h.global_position); k.set_brain(Brain.new()); k.control = true; return k
func charging_foe() -> void:
	var b := Hands.new(); b.does = func(it: Intent) -> void: it.aim = h.chest(); it.fireball = true
	f.set_brain(b)

func _icicle() -> void:
	print("сосулька")
	await fresh(10.0); var mana := h.mana; await cast("icicle"); check("стоит %.0f маны" % (mana - h.mana), near(mana - h.mana, Balance.ICICLE_COST, 1.2))
	await wait(0.12); check("вылетела одна, %.0f м/с, хватит на %.0f м" % [flying()[0].vel.length(), flying()[0].vel.length() * (flying()[0].life + 0.03)], flying().size() == 1 and near(flying()[0].vel.length(), Balance.ICICLE_SPEED))
	await wait(0.5); check("попала: урон %.1f, холода %.2f" % [got(Hit.Kind.ICE), f.chill], near(got(Hit.Kind.ICE), Balance.ICICLE_DAMAGE, 0.1) and near(f.chill, Balance.ICICLE_CHILL, 0.02))
	await fresh(8.0); shots.clear(); await cast("icicle", 2.4); check("держишь 2,4 с: брошено %d, враг замёрз %s" % [shots.icicle, f.frozen()], shots.icicle == 5 and f.frozen())
	await fresh(9.0); fire_at(3.0); await cast("icicle"); await wait(0.7); check("над огнём растаяла: урона %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) == 0.0 and flying().is_empty())
	await fresh(9.0); var v := vortex_at(Vector3(0, 0, 3)); await cast("icicle"); await wait(0.7); check("вихрь её съел и заледенел: лёд %.2f, урона %.1f" % [v.frost, got(Hit.Kind.ICE)], v.frost > 0.5 and got(Hit.Kind.ICE) == 0.0)
	await fresh(7.0); f.shield = true; mana = f.mana; await cast("icicle"); await wait(0.5); check("щит удержал: здоровье %.0f, холода %.2f" % [f.hp, f.chill], f.hp == f.hp_max and f.shield and near(f.chill, Balance.ICICLE_CHILL * Balance.SHIELD_COLD, 0.02))
	for q: Array in [[Mage.Mode.ICE, Balance.MODE_STRONG], [Mage.Mode.FIRE, Balance.MODE_WEAK]]:
		await fresh(7.0); h.set_mode(q[0]); await cast("icicle"); await wait(0.5); check("режим %s: урон %.1f, холода %.2f" % [Mage.Mode.keys()[q[0]], got(Hit.Kind.ICE), f.chill], near(got(Hit.Kind.ICE), Balance.ICICLE_DAMAGE * q[1], 0.1) and near(f.chill, Balance.ICICLE_CHILL * q[1], 0.02))
	await fresh(7.0); await cast("icicle", 0.03); f.global_position.x = 40.0; h.take_hit(Hit.make(Hit.Kind.BOLT, 5.0, f, h.chest())); await wait(0.3); check("удар сбил замах: в воздухе %d, в руке пусто" % flying().size(), flying().is_empty() and h.visual().find_children("ManaKnot*", "Node3D", false, false).is_empty())
	await wait(1.5); check("за собой всё убрала: осталось %d" % litter(), litter() == 0)

func _ice_beam() -> void:
	print("ледяной луч")
	await fresh(6.0); duel.score.clear(); var mana := h.mana; act = "ice_beam"; await wait(1.2); var spent := mana - h.mana + Balance.MANA_REGEN * 1.2
	check("за 1,2 с потрачено %.1f маны (5 и по 26 в секунду)" % spent, near(spent, Balance.ICE_BEAM_START + Balance.ICE_BEAM_COST * (1.2 - Balance.ICE_BEAM_WINDUP), 1.0))
	check("урона за секунду %.1f, холода %.2f" % [got(Hit.Kind.ICE), f.chill], near(got(Hit.Kind.ICE), Balance.ICE_BEAM_DPS, 1.0) and near(f.chill, Balance.ICE_BEAM_CHILL, 0.06))
	var sec := 1.0; while not f.frozen() and sec < 4.0: await wait(0.05); sec += 0.05
	check("замёрз через %.2f с под лучом" % sec, near(sec, 1.0 / Balance.ICE_BEAM_CHILL, 0.2)); act = ""; await wait(0.3); check("отпустил, луч погас: в мире %d, скилл выключен %s" % [Combat.fields(self).size(), h.act == Mage.Act.NONE], Combat.fields(self).is_empty() and h.act == Mage.Act.NONE)
	check("в счёте один каст и одно попадание: %s" % duel.score.words("ice_beam"), duel.score.words("ice_beam") == "1 из 1")
	await fresh(Balance.ICE_BEAM_RANGE + 0.9); await cast("ice_beam", 0.8); check("дальше %.0f м не достаёт: %.1f" % [Balance.ICE_BEAM_RANGE, got(Hit.Kind.ICE)], got(Hit.Kind.ICE) == 0.0)
	await fresh(Balance.ICE_BEAM_RANGE); await cast("ice_beam", 0.8); check("а на %.0f м достаёт: %.1f" % [Balance.ICE_BEAM_RANGE, got(Hit.Kind.ICE)], got(Hit.Kind.ICE) > 3.0)
	await behind_stone(); await cast("ice_beam", 0.9); check("сквозь камень не бьёт: %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) == 0.0)
	await fresh(7.0); var k := dummy(Vector3(0, 0, 1.5)); await cast("ice_beam", 1.0); check("бьёт только первого: рыцарю %.1f, магу за ним %.1f" % [k.hp_max - k.hp, got(Hit.Kind.ICE)], k.hp < k.hp_max - 5.0 and got(Hit.Kind.ICE) == 0.0); k.appear(false)
	await fresh(6.0); charging_foe(); await wait(0.3); await cast("ice_beam", 0.9); check("каст не сбивает: враг копит дальше, заряд %.2f" % f.charge, f.charge > 0.6 and f.chill > 0.2); f.set_brain(Brain.new())
	await fresh(8.0); var z := fire_at(2.0); await wait(0.05); var left := z.time_left(); await cast("ice_beam", 0.7); check("по пути гасит огонь: за полсекунды минус %.1f с" % (left - z.time_left() - 0.7), near(left - z.time_left() - 0.7, 0.5 * Balance.ICE_BEAM_COOLS * Balance.ICE_EATS_FIRE, 0.4))
	await fresh(8.0); var v := vortex_at(Vector3(0, 0, 2)); await cast("ice_beam", 0.8); check("вихрь леденит, а врага за ним бьёт: лёд %.2f, урон %.1f" % [v.frost, got(Hit.Kind.ICE)], near(v.frost, 0.6, 0.12) and got(Hit.Kind.ICE) > 3.0)
	await fresh(6.0); act = "ice_beam"; await wait(0.4); var through := Combat.ice_across(h, Vector3(-2, 1, 1), Vector3(2, 1, 1)); var aside := Combat.ice_across(h, Vector3(-2, 1, 8), Vector3(2, 1, 8)); check("разрез сквозь луч леденеет, мимо нет", through and not aside)
	var way := h.yaw; turn = Vector3(30, 0, 0); await wait(0.3); var turned := rad_to_deg(absf(angle_difference(way, h.yaw))); turn = Vector3.ZERO; check("за 0,3 с повернулся на %.0f градусов" % turned, near(turned, Balance.ICE_BEAM_TURN * 0.3, 4.0))
	h.take_hit(Hit.make(Hit.Kind.BOLT, 5.0, f, h.chest())); await wait(0.02); check("удар по магу сбил луч", h.casting == null and Combat.fields(self).is_empty()); act = ""
	await fresh(6.0); f.shield = true; mana = f.mana; await cast("ice_beam", 2.4); check("щит держит: здоровье %.0f, холода %.2f, маны ушло %.0f" % [f.hp, f.chill, mana - f.mana], f.hp == f.hp_max and not f.frozen() and near(f.chill, 2.2 * Balance.ICE_BEAM_CHILL * Balance.SHIELD_COLD, 0.08)); f.shield = false
	await fresh(6.0); h.mana = 20.0; act = "ice_beam"; await wait(2.1); check("мана кончилась, луч погас сам, копит дальше: %.0f" % h.mana, h.casting == null and h.mana > 1.0); act = ""; h.mana = 10.0; shots.clear(); await cast("ice_beam", 0.1); check("на 10 маны не начинает: кастов %d" % shots.get("ice_beam", 0), shots.get("ice_beam", 0) == 0)
	await fresh(6.0); act = "ice_beam"; await wait(0.6); f.global_position.x += 0.0; var line: Field = Combat.fields(self)[0]
	check("врагу под лучом опасно: стоять %.1f, вбок %.1f, хозяину %.1f" % [line.danger(f.global_position, Vector3.ZERO, 0.4), line.danger(f.global_position, Vector3(4.6, 0, 0), 0.4), line.danger(h.global_position, Vector3.ZERO, 0.4)], line.danger(f.global_position, Vector3.ZERO, 0.4) > 2.0 and line.danger(f.global_position, Vector3(4.6, 0, 0), 0.4) < 1.0 and line.danger(h.global_position, Vector3.ZERO, 0.4) == 0.0)
	h.reset(h.global_position, f.global_position); act = ""; await wait(0.1); check("новый бой посреди луча: в мире пусто", Combat.fields(self).is_empty())
	await wait(2.5); check("за собой всё убрал: осталось %d" % litter(), litter() == 0)

func _shackles() -> void:
	print("оковы")
	var B := Balance
	await fresh(9.0); var mana := h.mana; act = "shackles"; await wait(0.6); var half := h.casting.charging(); check("копит: за 0,6 с заряд %.2f" % half, near(half, 0.5, 0.03)); act = ""; await wait(0.02)
	await fresh(9.0); await wait(0.2); mana = h.mana; act = "shackles"; await wait(B.SHACKLES_CHARGE + 0.05); var spent := mana - h.mana + B.MANA_REGEN * (B.SHACKLES_CHARGE + 0.05)
	check("полный стоит %.1f маны, заряд %.2f" % [spent, h.casting.charging()], near(spent, B.SHACKLES_COST_FULL, 1.5) and h.casting.charging() == 1.0); act = ""; await wait(0.03)
	var p: Projectile = flying()[0]; check("полные летят %.0f м/с, радиус %.2f" % [p.vel.length(), p.radius], near(p.vel.length(), B.SHACKLES_SPEED.y, 0.1) and near(p.radius, B.SHACKLES_RADIUS.y, 0.01))
	await wait(0.45); check("попали: урон %.1f, холода %.2f, ноги держат ещё %.2f с" % [got(Hit.Kind.ICE), f.chill, f.bound_left], near(got(Hit.Kind.ICE), B.SHACKLES_DAMAGE.y, 0.1) and near(f.chill, B.SHACKLES_CHILL.y, 0.02) and near(f.bound_left, B.SHACKLES_BIND.y, 0.3)); check("кольцо на ногах, счёт %s" % duel.score.words("shackles"), f.visual().has_node("Shackles"))
	var walk := Hands.new(); walk.does = func(it: Intent) -> void: it.aim = h.chest(); it.move = Vector2(1, 0); it.dash = true; it.bolt = true
	f.set_brain(walk); var at := f.global_position; await wait(1.0); check("не идёт и не рвётся: ушёл на %.2f м, а снаряды летят: %.0f урона мне" % [at.distance_to(f.global_position), own], at.distance_to(f.global_position) < 0.05 and own > 0.0); await wait(1.6)
	check("отпустило: идёт, кольца нет", at.distance_to(f.global_position) > 0.3 and not f.visual().has_node("Shackles")); f.set_brain(Brain.new())
	await fresh(7.0); await wait(0.2); mana = h.mana; await cast("shackles"); await wait(0.25); spent = mana - h.mana + B.MANA_REGEN * 0.31; await wait(0.5); var c := B.SHACKLES_MIN / B.SHACKLES_CHARGE
	check("быстрое нажатие: %.0f маны, урон %.1f, ноги держат %.2f с" % [spent, got(Hit.Kind.ICE), f.bound_left], near(spent, lerpf(B.SHACKLES_COST_START, B.SHACKLES_COST_FULL, c), 1.5) and near(got(Hit.Kind.ICE), lerpf(B.SHACKLES_DAMAGE.x, B.SHACKLES_DAMAGE.y, c), 0.3) and f.bound_left > 0.4 and f.bound_left < 1.2)
	await fresh(7.0); f.shield = true; await cast("shackles", 1.3); await wait(0.6); check("щит сломан, но ноги свободны, холода %.2f" % f.chill, f.bound_left == 0.0 and not f.shield and f.chill > 0.1 and not f.visual().has_node("Shackles")); f.shield = false
	await fresh(9.0); act = "shackles"; await wait(0.8); h.take_hit(Hit.make(Hit.Kind.BOLT, 5.0, f, h.chest())); act = ""; await wait(0.1); check("удар сбил заряд: в воздухе %d" % flying().size(), flying().is_empty() and h.casting == null)
	await fresh(9.0); fire_at(3.0); await cast("shackles", 1.3); await wait(0.6); check("полные прошли сквозь столб огня и подтаяли: урона %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) > 2.0 and got(Hit.Kind.ICE) < B.SHACKLES_DAMAGE.y * 0.8)
	await fresh(9.0); fire_at(3.0); await cast("shackles", 0.1); await wait(0.8); check("а слабые в нём растаяли: урона %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) == 0.0 and f.bound_left == 0.0)
	await fresh(9.0); var v := vortex_at(Vector3(0, 0, 3)); await cast("shackles", 1.3); await wait(0.6); check("вихрь съел их и заледенел: лёд %.2f" % v.frost, v.frost > 0.8 and f.bound_left == 0.0)
	await fresh(7.0); await cast("shackles", 1.3); await wait(0.5); burn(); await wait(0.1); check("огонь освободил ноги", f.bound_left == 0.0 and not f.visual().has_node("Shackles"))
	await fresh(7.0); await cast("shackles", 1.3); await wait(0.5); await fresh(7.0); await wait(0.1); check("новый бой: кольца нет", not f.visual().has_node("Shackles") and f.bound_left == 0.0)
	h.mana = 14.0; act = "shackles"; await wait(1.4); check("маны мало: копит, на сколько хватает: заряд %.2f" % h.casting.charging(), h.casting.charging() > 0.3 and h.casting.charging() < 1.0); act = ""
	for q: Array in [[Mage.Mode.ICE, B.MODE_STRONG, B.MODE_WIDE], [Mage.Mode.FIRE, B.MODE_WEAK, B.MODE_NARROW]]:
		await fresh(9.0); h.set_mode(q[0]); await cast("shackles", 1.3 / minf(1.0, h.pace(Spells.School.ICE))); await wait(0.03); p = flying()[0]; var r := p.radius; await wait(0.5); check("режим %s: урон %.1f, радиус %.2f, ноги %.1f с" % [Mage.Mode.keys()[q[0]], got(Hit.Kind.ICE), r, f.bound_left], near(got(Hit.Kind.ICE), B.SHACKLES_DAMAGE.y * q[1], 0.1) and near(r, B.SHACKLES_RADIUS.y * q[2], 0.01) and near(f.bound_left, B.SHACKLES_BIND.y * q[1], 0.3))
	h.set_mode(Mage.Mode.NONE); await fresh(7.0); await wait(3.0); check("за собой всё убрали: осталось %d" % litter(), litter() == 0)

## Град в точку at. Всё, что упало, складывает в fell: [когда, где, на камень ли].
func hail_at(at: Vector3, fell: Array) -> Field:
	var s: Field = h.spell("hail").call_down(at)
	s.connect("landed", func(p: Vector3, stone: bool) -> void: fell.append([s.age, p, stone]))
	return s

func _hail() -> void:
	print("град")
	var B := Balance; var fell := []; var zero := Vector3(0, 0, -2)
	await fresh(8.0); await wait(0.1); duel.score.clear(); var mana := h.mana; act = "hail"; await wait(B.HAIL_CAST + 0.03); act = ""
	var s: Field = Combat.fields(self)[0]; s.connect("landed", func(p: Vector3, stone: bool) -> void: fell.append([s.age, p, stone]))
	check("стоит %.0f маны, метка под врагом" % (mana - h.mana + B.MANA_REGEN * 0.48), near(mana - h.mana + B.MANA_REGEN * 0.48, B.HAIL_COST, 1.0) and s.global_position.distance_to(f.global_position) < 0.05)
	var sec := 0.0; var ice_in := 0.0
	while s.is_in_group("fields") and sec < 6.0: await wait(0.05); sec += 0.05; if f.frozen() and ice_in == 0.0: ice_in = s.age
	check("первая глыба через %.2f с, всего %d за %.1f с" % [fell[0][0], fell.size(), fell[-1][0] - fell[0][0]], fell[0][0] >= B.HAIL_DELAY - 0.01 and near(fell.size(), B.HAIL_LASTS / B.HAIL_EVERY, 1.0) and near(fell[-1][0], B.HAIL_DELAY + B.HAIL_LASTS, 0.2))
	var far := 0.0; for q: Array in fell: far = maxf(far, (q[1] as Vector3).distance_to(zero))
	check("все внутри круга: самая дальняя %.2f м от середины и бьёт ещё на %.1f" % [far, B.HAIL_BITE], far + B.HAIL_BITE <= B.HAIL_RADIUS + 0.01)
	check("простоял в нём всё время: урон %.0f, замёрз через %.1f с" % [got(Hit.Kind.ICE), ice_in], got(Hit.Kind.ICE) >= 20.0 and got(Hit.Kind.ICE) <= 50.0 and ice_in > 1.0)
	check("в счёте один каст и одно попадание: %s" % duel.score.words("hail"), duel.score.words("hail") == "1 из 1")
	var sum := 0.0; var most := 0.0
	for i in 8: await fresh(8.0); hail_at(zero, []); await wait(3.8); sum += got(Hit.Kind.ICE) / 8.0; most = maxf(most, got(Hit.Kind.ICE))
	check("в среднем по стоящему %.0f, больше всего %.0f" % [sum, most], sum > 22.0 and sum < 42.0 and most <= 55.0)
	await fresh(8.0); hail_at(zero, []); await wait(0.3); f.global_position.x += B.HAIL_RADIUS + B.BODY_RADIUS + 0.02; await wait(3.6); check("вышел за край метки: урона %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) == 0.0)
	await fresh(8.0); var walk := Hands.new(); walk.does = func(it: Intent) -> void: it.aim = h.chest(); it.move = Vector2(1, 0)
	hail_at(zero, []); await wait(0.25); f.set_brain(walk); await wait(3.4); check("увидел метку и просто пошёл прочь: урона %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) <= 5.0); f.set_brain(Brain.new())
	await fresh(14.0); await cast("hail"); await wait(0.5); s = Combat.fields(self)[0]; check("дальше %.0f м не ставится: %.2f" % [B.HAIL_REACH, s.global_position.distance_to(h.global_position)], near(s.global_position.distance_to(h.global_position), B.HAIL_REACH, 0.05))
	await fresh(8.0); hail_at(h.global_position, []); await wait(3.8); check("хозяина под своим градом бьёт: %.0f" % own, own >= 15.0)
	await fresh(8.0); f.global_position.x = 9.0; var z := fire_at(-2.0); await wait(0.05); var left := z.time_left(); fell = []; hail_at(zero, fell); await wait(1.6); var ate := left - z.time_left() - 1.6; check("гасит под собой огонь: за %d глыб минус %.1f с" % [fell.size(), ate], ate > 0.5)
	await fresh(8.0); f.global_position.x = 9.0; var v := vortex_at(zero); v.life = 9.0; hail_at(zero, []); await wait(1.6); check("вихрь под градом леденеет: %.2f" % v.frost, v.frost > 0.6)
	await fresh(8.0); s = hail_at(zero, []); check("пока только метка, разрез над ней не леденеет", not Combat.ice_across(h, Vector3(-3, 1, -2), Vector3(3, 1, -2))); await wait(0.8); check("а сквозь град леденеет", Combat.ice_across(h, Vector3(-3, 1, -2), Vector3(3, 1, -2)) and not Combat.ice_across(h, Vector3(-3, 1, 3), Vector3(3, 1, 3)))
	await fresh(8.0); s = hail_at(zero, []); await wait(0.6); s.blow(Vector3.RIGHT, f); await wait(1.2); check("порыв снёс град на %.1f м, теперь он чужой" % s.global_position.distance_to(zero), near(s.global_position.distance_to(zero), B.HAIL_DRIFT, 0.3) and s.source == f)
	await fresh(8.0); fell = []; s = hail_at(zero, fell); await wait(0.7); Combat.heat(self, zero, zero, 2.0, 1.0, h); await wait(3.4); check("фаербол его подтопил: глыб %d вместо 20" % fell.size(), fell.size() < 16 and fell.size() > 10)
	for q: Array in [[Mage.Mode.ICE, "лёд"], [Mage.Mode.FIRE, "огонь"]]:
		await fresh(8.0); h.set_mode(q[0]); fell = []; s = hail_at(zero, fell); var wide: float = s.radius; await wait(4.0); check("режим %s: круг %.2f м, глыб %d, по стоящему %.0f" % [q[1], wide, fell.size(), got(Hit.Kind.ICE)], fell.size() > 24 and got(Hit.Kind.ICE) > sum * 0.7 if q[0] == Mage.Mode.ICE else fell.size() < 10 and got(Hit.Kind.ICE) < sum)
	h.set_mode(Mage.Mode.NONE)
	await fresh(8.0); act = "hail"; await wait(0.3); h.take_hit(Hit.make(Hit.Kind.BOLT, 5.0, f, h.chest())); act = ""; await wait(0.4); check("удар сбил каст: в мире %d" % Combat.fields(self).size(), Combat.fields(self).is_empty() and h.casting == null)
	await fresh(8.0); s = hail_at(zero, []); await wait(0.9); var stay := s.danger(zero, Vector3.ZERO, 0.4); var go := s.danger(zero + Vector3(2.4, 0, 0), Vector3(4.6, 0, 0), 0.4); var out := s.danger(zero + Vector3(4, 0, 0), Vector3.ZERO, 0.4); check("врагам видно, где опасно: в середине %.1f, выходит %.1f, снаружи %.1f" % [stay, go, out], stay >= 3.0 and go == 0.0 and out == 0.0)
	# над колонной глыбы бьются о неё, а не проходят насквозь
	await behind_stone(); var way := (f.global_position - h.global_position).normalized(); var col := Combat.ray(h, h.chest(), f.chest()); fell = []; hail_at(Field.flat(col.position) + way * 0.5, fell); await wait(3.8); check("о колонну разбилось %d из %d" % [fell.filter(func(q: Array) -> bool: return q[2]).size(), fell.size()], fell.any(func(q: Array) -> bool: return q[2]))
	await fresh(8.0); hail_at(zero, []); await wait(1.0); await fresh(8.0); await wait(0.6); check("новый бой: град кончился, урона %.1f" % got(Hit.Kind.ICE), Combat.fields(self).is_empty() and got(Hit.Kind.ICE) == 0.0)
	await wait(3.0); check("за собой всё убрал: осталось %d" % litter(), litter() == 0)

## Лёд, который лежит в мире: такими будут стена и наледь. wall: стоит стеной, пока не треснет.
class Lump extends Field:
	var cracked := 0; var by: Mage; var wall := false
	func _ready() -> void:
		if not wall: return
		var b := StaticBody3D.new(); b.collision_layer = Combat.LAYER_WORLD; b.collision_mask = 0; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(4, 2.4, 0.4); c.shape = s; c.position.y = 1.2; b.add_child(c); add_child(b)
	func cold() -> bool: return true
	func covers(a: Vector3, b: Vector3, wide: float) -> bool: return gap(global_position, a, b) < 0.6 + wide
	func crack(who: Mage) -> void:
		cracked += 1; by = who
		if wall: (get_child(0) as StaticBody3D).collision_layer = 0; gone(0.1)
func lump(at: Vector3, wall := false) -> Lump: var q := Lump.new(); q.wall = wall; q.place(f, "", at); return q

## Удар в землю и всё, что волна успела за полсекунды.
func quake() -> void: await cast("shatter"); await wait(Balance.SHATTER_WINDUP + 0.45)

func _shatter() -> void:
	print("раскол")
	var B := Balance; var none := Vector3.ZERO
	await fresh(5.0); await wait(0.1); duel.score.clear(); var mana := h.mana; ice(1.0); await cast("shatter", B.SHATTER_WINDUP - 0.03); check("пока замах, волны нет", Combat.fields(self).is_empty() and h.casting != null); await wait(0.05)
	check("стоит %.0f маны, волна пошла" % (mana - h.mana + B.MANA_REGEN * 0.27), near(mana - h.mana + B.MANA_REGEN * 0.27, B.SHATTER_COST, 0.6) and Combat.fields(self).size() == 1)
	await wait(0.45); check("замёрзшего разбил: урон %.1f, льда на нём нет, счёт %s" % [got(Hit.Kind.ICE), duel.score.words("shatter")], near(got(Hit.Kind.ICE), B.SHATTER_FROZEN * B.CRACK_DAMAGE, 0.1) and not f.frozen() and f.chill == 0.0 and duel.score.words("shatter") == "1 из 1")
	check("волна ушла, хозяин цел", Combat.fields(self).is_empty() and own == 0.0 and h.casting == null)
	await fresh(5.0); await quake(); check("тёплого в 5 м не трогает: %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) == 0.0)
	await fresh(2.6); await quake(); check("тёплого вблизи задевает: %.1f" % got(Hit.Kind.ICE), near(got(Hit.Kind.ICE), B.SHATTER_PLAIN, 0.1))
	await fresh(5.0); ice(0.5); await quake(); var once := got(Hit.Kind.ICE); await quake(); check("озябшего наполовину: %.1f, холод ушёл в удар, второй раз %.1f" % [once, got(Hit.Kind.ICE) - once], near(once, B.SHATTER_COLD.x + 0.5 * B.SHATTER_COLD.y, 0.1) and near(got(Hit.Kind.ICE), once, 0.1) and f.chill == 0.0)
	Balance.SHATTER_EATS = false; await fresh(5.0); ice(0.5); await quake(); check("правило «холод остаётся»: холода %.2f" % f.chill, f.chill > 0.4); Balance.SHATTER_EATS = true
	await fresh(5.0); ice(0.0, 0.0, {bind = 2.0}); await quake(); check("примёрзли ноги: %.1f, и лёд с них сбит" % got(Hit.Kind.ICE), near(got(Hit.Kind.ICE), B.SHATTER_PLAIN + B.SHATTER_BOUND, 0.1) and f.bound_left == 0.0)
	await fresh(B.SHATTER_REACH + 1.4); ice(1.0); await quake(); check("дальше %.0f м не достаёт: %.1f" % [B.SHATTER_REACH, got(Hit.Kind.ICE)], got(Hit.Kind.ICE) == 0.0)
	await behind_stone(); var way := (h.global_position - f.global_position).normalized(); h.global_position = f.global_position + way * 5.2; await wait(0.05); ice(1.0); var hid := Combat.wall_between(h, h.chest(), f.chest()); await quake(); check("камень волну остановил: до замёрзшего за ним %.1f м, урона %.1f" % [h.global_position.distance_to(f.global_position), got(Hit.Kind.ICE)], hid and got(Hit.Kind.ICE) == 0.0 and h.global_position.distance_to(f.global_position) < B.SHATTER_REACH - 0.5)
	await fresh(5.0); ice(0.6); f.shield = true; mana = f.mana; await quake(); check("щит держит: здоровье %.0f, маны ушло %.0f, холод остался %.2f" % [f.hp, mana - f.mana, f.chill], f.hp == f.hp_max and mana - f.mana > 5.0 and f.chill > 0.5); f.shield = false
	await fresh(6.0); f.global_position.x = 9.0; var a := lump(Vector3(0, 0, 0)); var b := lump(Vector3(0, 0, -4.5)); await quake(); check("ледяное вокруг треснуло по разу: рядом %d, дальше волны %d" % [a.cracked, b.cracked], a.cracked == 1 and a.by == h and b.cracked == 0)
	await fresh(6.0); ice(1.0); a = lump(Vector3(0, 0, 1.0), true); await wait(0.05); check("стена заслоняет", Combat.wall_between(h, h.chest(), f.chest())); await quake(); check("снёс ледяную стену и достал того, кто за ней: %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) > 30.0)
	await fresh(8.0); var v := vortex_at(Vector3(0, 0, 3)); v.frost = 0.8; await cast("shatter"); await wait(B.SHATTER_WINDUP + 0.1); check("ледяной вихрь разлетелся на %d сосулек" % flying().size(), flying().size() == B.SHATTER_SPIKES and v.over); await wait(0.4); check("одна попала во врага: урон %.1f, холода %.2f" % [got(Hit.Kind.ICE), f.chill], near(got(Hit.Kind.ICE), B.ICICLE_DAMAGE, 0.1) and near(f.chill, B.ICICLE_CHILL, 0.05))
	await fresh(6.0); v = vortex_at(f.global_position + Vector3(0, 0, 0.9)); v.frost = 0.8; await quake(); check("враг у самой воронки: сосульки и волна следом, всего %.1f" % got(Hit.Kind.ICE), got(Hit.Kind.ICE) >= 8.9 and got(Hit.Kind.ICE) < 34.0)
	await fresh(8.0); v = vortex_at(Vector3(0, 0, 3)); v.frost = 0.2; await quake(); check("обычный вихрь не тронул", not v.over and got(Hit.Kind.ICE) == 0.0)
	await fresh(5.0); duel.score.clear(); var k := dummy(h.global_position + Vector3(3.0, 0, 0)); ice(1.0); k.chill = 0.5; await quake(); check("рыцаря рядом тоже: %.1f, а в счёте один каст, одно попадание: %s" % [k.hp_max - k.hp, duel.score.words("shatter")], k.hp_max - k.hp > 10.0 and k.hp_max - k.hp < 14.5 and duel.score.words("shatter") == "1 из 1"); k.appear(false)
	for q: Array in [[Mage.Mode.ICE, B.MODE_STRONG, 7.7], [Mage.Mode.FIRE, B.MODE_WEAK, 5.0]]:
		await fresh(q[2]); h.set_mode(q[0]); ice(1.0); f.frozen_left = 1.2; await quake(); check("режим %s: замёрзшему в %.1f м %.1f" % [Mage.Mode.keys()[q[0]], q[2], got(Hit.Kind.ICE)], near(got(Hit.Kind.ICE), B.SHATTER_FROZEN * B.CRACK_DAMAGE * q[1], 0.1))
	h.set_mode(Mage.Mode.NONE)
	await fresh(5.0); ice(1.0); act = "shatter"; await wait(0.15); h.take_hit(Hit.make(Hit.Kind.BOLT, 5.0, f, h.chest())); act = ""; await wait(0.4); check("удар сбил замах: волны нет, ком маны из рук пропал", Combat.fields(self).is_empty() and got(Hit.Kind.ICE) == 0.0 and h.visual().find_children("*", "MeshInstance3D", false, false).all(func(n: MeshInstance3D) -> bool: return n.mesh != IceShotsFx.spike(0) and n.mesh != IceShotsFx.spike(1) and n.mesh != IceShotsFx.spike(2)))
	await fresh(5.0); h.chill = 0.8; ice(1.0); await quake(); check("своего холода не бьёт: мне %.1f" % own, own == 0.0)
	await fresh(5.0); await cast("shatter"); await wait(0.22); await fresh(5.0); await wait(0.1); check("новый бой посреди волны: в мире пусто", Combat.fields(self).is_empty())
	await wait(3.0); check("за собой всё убрал: осталось %d" % litter(), litter() == 0)
