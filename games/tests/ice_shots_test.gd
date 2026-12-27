extends "res://tests/bench.gd"
## Лёд, снаряды: холод на телах, сосулька, луч, оковы, град, раскол.
## godot --headless --fixed-fps 120 --path . res://tests/ice_shots_test.tscn [-- only=icicle,hail]
var only := PackedStringArray()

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
