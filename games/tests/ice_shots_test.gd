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
	await open(["icicle", "ice_beam", "shackles", "hail", "shatter"])
	take_hands()
	if does("body"): await _body()
	h.spell_cast.connect(func(id: String) -> void: shots[id] = shots.get(id, 0) + 1)
	if does("icicle"): await _icicle()
	finish()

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
	await fresh(7.0); await cast("icicle", 0.03); f.global_position.x = 40.0; h.take_hit(Hit.make(Hit.Kind.BOLT, 5.0, f, h.chest())); await wait(0.3); check("удар сбил замах: в воздухе %d, в руке пусто" % flying().size(), flying().is_empty() and h.visual().find_children("*", "MeshInstance3D", false, false).all(func(n: MeshInstance3D) -> bool: return n.mesh != IceShotsFx.spike(0) and n.mesh != IceShotsFx.spike(1) and n.mesh != IceShotsFx.spike(2)))
	await wait(1.5); check("за собой всё убрала: осталось %d" % litter(), litter() == 0)
