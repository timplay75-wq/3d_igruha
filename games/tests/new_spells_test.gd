extends "res://tests/bench.gd"
## Ледяное дыхание, ледяные клыки, рой искр, рывок на себя: цифры, режимы, стихии, уборка за собой. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/new_spells_test.tscn [-- only=breath,pull]
var only: PackedStringArray = []

func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func count(g: String) -> int: return get_tree().get_nodes_in_group(g).size()
func chest_to(from: Fighter, to: Fighter) -> Vector3: return (to.chest() - from.chest()).normalized()

func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("only="): only = s.trim_prefix("only=").split(",")
	await open(Kit.WIND)
	Balance.ICE_TRACES = false             # следы проверяет clash_test
	take_hands()
	for part: String in ["breath", "spikes", "swarm", "pull"]:
		if only.is_empty() or part in only: await call("_" + part)
	finish()

## Пятно огня или льда: круг радиусом 1,2 м, считает, сколько жара ему дали.
class Patch extends Field:
	var ice := false
	var got := 0.0
	func hot() -> bool: return not ice
	func cold() -> bool: return ice
	func covers(a: Vector3, b: Vector3, wide: float) -> bool: return gap(global_position, a, b) < 1.2 + wide
	func warm(k: float, _who: Mage) -> void: got += k
	func cool(k: float, _who: Mage) -> void: got -= k
func patch(ice: bool, z: float) -> Patch:
	var p := Patch.new()
	p.ice = ice
	p.place(h, "", Vector3(0, 0, z))
	return p

## Враг в dist метрах, но в стороне на deg градусов от того, куда смотрит герой.
func aside(dist: float, deg: float) -> void:
	await fresh(dist)
	h.global_position = Vector3(0, 0, 3)
	f.global_position = h.global_position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(deg)) * dist
	turn = h.global_position + Vector3(0, 0, -5) - f.global_position
	for m: Mage in [h, f]: m.reset_physics_interpolation()
	await wait(0.15)

# ------------------------------------------------------------ дыхание
func ice() -> float: return got(Hit.Kind.ICE)
func _breath() -> void:
	Kit.slots[0] = "ice_breath"
	await fresh(3.0); duel.score.clear(); var m0 := h.mana; var t0 := h.clock; act = "ice_breath"
	await wait(Balance.BREATH_WINDUP - 0.04); var early := ice(); await wait(1.04)
	var spent := m0 - h.mana + Balance.MANA_REGEN * (h.clock - t0)
	check("дыхание: в замахе урон %.1f, за секунду %.1f, маны ушло %.1f, холод %.2f" % [early, ice(), spent, f.chill], early == 0.0 and near(ice(), Balance.BREATH_DPS, 1.0) and near(spent, Balance.BREATH_START + Balance.BREATH_COST, 2.0) and f.chill > 0.3 and f.frozen_left <= 0.0)
	var sec := 1.24
	while f.frozen_left <= 0.0 and sec < 4.0: await wait(0.05); sec += 0.05
	check("заморозило через %.1f с от нажатия" % sec, sec > 1.7 and sec < 2.6)
	act = ""; await wait(0.3)
	check("отпустил: струи в мире нет, каст кончен, в счёте %s" % duel.score.words("ice_breath"), count("fields") == 0 and h.casting == null and duel.score.words("ice_breath") == "1 из 1")
	for q: Array in [[4.2, 0.0, true], [5.6, 0.0, false], [3.0, 24.0, true], [3.0, 42.0, false], [2.0, 120.0, false]]:
		await aside(q[0], q[1]); act = "ice_breath"; await wait(0.7); act = ""; await wait(0.2); turn = Vector3.ZERO
		check("враг в %.1f м, в стороне на %.0f градусов: %.1f" % [q[0], q[1], ice()], (ice() > 0.0) == q[2])
	await fresh(3.0); h.global_position = Vector3(-4.0, 0, -3.9); f.global_position = Vector3(-7.4, 0, -3.9); act = "ice_breath"; await wait(0.8); act = ""; check("за колонной не достаёт: %.1f" % ice(), ice() == 0.0); await wait(0.2)
	await fresh(4.0); var p := patch(false, 0.2); act = "ice_breath"; await wait(1.24); act = ""; check("гасит огонь на земле: %.2f за секунду" % p.got, near(p.got, -Balance.BREATH_COOLS, 0.2)); await wait(0.2)
	await fresh(4.0); var v := Vortex.spawn(f, Vector3.BACK); v.vel = Vector3.ZERO; v.global_position = Vector3(0, 0, -0.5); act = "ice_breath"; await wait(0.8); act = ""; check("студит вихрь: холод %.2f" % v.frost, v.frost > 0.2); await wait(0.2)
	await fresh(4.0); var w := IceWall.raise(h, "ice_wall", Vector3(0, 0, -0.4)); await wait(0.4); w.hp *= 0.5; var hp := w.hp; act = "ice_breath"; await wait(1.0); act = ""; check("крепит ледяную стену: %.0f -> %.0f, за ней врагу %.1f" % [hp, w.hp, ice()], w.hp > hp and ice() == 0.0); await wait(0.2)
	# ветер врага сквозь струю леденеет
	await fresh(4.0); act = "ice_breath"; await wait(0.6); var b := Projectile.spawn(f, Projectile.Kind.BLADE, 0.0, chest_to(f, h)); await wait(0.1); check("разрез сквозь струю леденеет: %s" % (not is_instance_valid(b) or b.iced), not is_instance_valid(b) or b.iced); act = ""; await wait(0.6)
	for mode in 3:
		await fresh(3.0); h.set_mode(mode as Mage.Mode); act = "ice_breath"; await wait(0.8); var c := f.chill; act = ""
		print("    режим %d: урон %.1f, холод %.2f, маны осталось %.0f" % [mode, ice(), c, h.mana]); await wait(0.2)
	await fresh(5.4); h.set_mode(Mage.Mode.ICE); await cast("chill"); await wait(0.3); var deep := h.deep(); act = "ice_breath"; await wait(0.8); act = ""; check("двойной лёд %s: достаёт и до 5,4 м: %.1f" % [deep, ice()], not deep or ice() > 0.0); await wait(0.3)
	await fresh(3.0); act = "ice_breath"; await wait(0.7); poke_h(16.0, 0.3); await wait(0.1); act = ""; check("сильный удар сбивает дыхание, струи нет", h.casting == null and count("fields") == 0); await wait(0.4)
	await fresh(3.0); h.mana = 6.0; act = "ice_breath"; await wait(0.4); check("почти без маны не начинает", h.casting == null and ice() == 0.0); act = ""
	await fresh(3.0); h.mana = 24.0; act = "ice_breath"; await wait(1.4); check("мана кончилась, дыхание тоже: %.1f" % h.mana, count("fields") == 0); act = ""; await wait(0.3)
func poke_h(dmg: float, stagger: float) -> void:
	var x := Hit.make(Hit.Kind.BLADE, dmg, f, h.chest())
	x.stagger = stagger
	h.take_hit(x)

# ------------------------------------------------------------ клыки
func _spikes() -> void:
	Kit.slots[0] = "ice_spikes"
	await fresh(5.0); duel.score.clear(); var m0 := h.mana; await cast("ice_spikes"); await wait(0.36); var seen := count("fields"); var left := m0 - h.mana + Balance.MANA_REGEN * 0.42
	await wait(0.44); var early := ice(); await wait(0.18); var late := ice()
	check("клыки: метка лежит (%d), до удара %.0f, удар %.0f, холод %.2f, оглушён %s, мана %.0f" % [seen, early, late, f.chill, f.act == Mage.Act.STAGGER, left], seen == 1 and early == 0.0 and near(late, Balance.SPIKES_DAMAGE, 1.0) and f.chill > 0.4 and f.act == Mage.Act.STAGGER and near(left, Balance.SPIKES_COST, 1.5))
	await wait(0.5); check("подброс прошёл, свободен: %s" % (f.act != Mage.Act.STAGGER), f.act != Mage.Act.STAGGER and absf(f.visual().position.y) < 0.01)
	var cold := false; for q in Combat.fields(self): cold = cold or q.cold()
	check("пока стоят, это лёд", cold); await wait(2.4); check("осыпались, в мире пусто: %d, в счёте %s" % [count("fields"), duel.score.words("ice_spikes")], count("fields") == 0 and duel.score.words("ice_spikes") == "1 из 1")
	await fresh(5.0); await cast("ice_spikes"); await wait(0.4); f.global_position += Vector3(2.8, 0, 0); f.reset_physics_interpolation(); await wait(0.5); check("ушёл с метки: %.0f" % ice(), ice() == 0.0); await wait(1.6)
	await fresh(5.0); f.shield = true; var fm := f.mana; await cast("ice_spikes"); await wait(0.95); check("щит держит: урон %.0f, холод %.2f, щиту стоило %.0f" % [ice(), f.chill, fm - f.mana], ice() == 0.0 and f.act != Mage.Act.STAGGER); f.shield = false; await wait(1.6)
	await fresh(1.2); await cast("ice_spikes"); await wait(1.0); check("свои клыки бьют и хозяина: %.0f" % own, own > 0.0); await wait(1.6)
	await fresh(5.0); var p := patch(false, -2.0); await cast("ice_spikes"); await wait(1.0); check("гасят огонь под собой: %.2f" % p.got, near(p.got, -Balance.SPIKES_COOLS, 0.05)); await wait(1.6)
	await fresh(5.0); await cast("ice_spikes"); await wait(1.0); Combat.heat(self, f.global_position, f.global_position, 0.5, 1.0, h); await wait(0.1); check("огонь их топит раньше срока", count("fields") == 0); await wait(0.6)

# ------------------------------------------------------------ рой
func fire() -> float:
	var n := 0.0
	for k: int in hits: n += hits[k]
	return n
func _swarm() -> void:
	Kit.slots[0] = "fire_swarm"
	for q: Array in [[7.0, 5], [3.0, 5], [1.6, 5], [10.0, 5]]:
		await fresh(q[0]); duel.score.clear(); await cast("fire_swarm"); await wait(0.25); var early := count("projectiles"); await wait(1.5)
		check("рой с %.1f м: в замахе летит %d, урон %.0f, горит %s, в счёте %s" % [q[0], early, fire(), f.burn_left > 0.0, duel.score.words("fire_swarm")], early == 0 and fire() >= Balance.SWARM_DAMAGE * q[1] and f.burn_left > 0.0 and duel.score.words("fire_swarm") == "1 из 1" and own == 0.0)
	await fresh(8.0); await cast("fire_swarm"); await wait(0.45); f.global_position += Vector3(2.5, 0, 0); f.reset_physics_interpolation(); await wait(1.2); check("враг отошёл на 2,5 м: искры довернули, %.0f" % fire(), fire() >= Balance.SWARM_DAMAGE * 3.0)
	await fresh(6.0); f.global_position = Vector3(0, 0, 9); h.global_position = Vector3(0, 0, 0); turn = Vector3(0, 0, -18); await wait(0.1); await cast("fire_swarm"); await wait(1.5); turn = Vector3.ZERO; check("за спину не разворачиваются: %.0f" % fire(), fire() == 0.0)
	await fresh(8.0); await cast("fire_swarm"); await wait(0.36); var from := count("projectiles"); var one: Projectile = null
	for q in get_tree().get_nodes_in_group("projectiles"): one = q
	var got_ := [false]
	if one:
		one.clashed.connect(func(_at: Vector3) -> void: got_[0] = true); var b := Projectile.spawn(f, Projectile.Kind.BOLT, 0.0, -one.vel.normalized()); b.global_position = one.global_position + one.vel.normalized() * 1.2
	await wait(0.2); check("мана-снаряд сбивает искру (летело %d): %s" % [from, got_[0]], got_[0]); await wait(1.0)
	await fresh(6.0); act = "fire_swarm"; await wait(0.2); act = ""; poke_h(16.0, 0.3); await wait(0.6); check("сбили замах: ни одной искры", fire() == 0.0 and count("projectiles") == 0)
	for mode in 3:
		await fresh(6.0); h.set_mode(mode as Mage.Mode); await cast("fire_swarm"); await wait(1.5); print("    режим %d: урон %.1f" % [mode, fire()])
	await fresh(7.0); await wait(1.0); var before := Fx.world.get_child_count(); await cast("fire_swarm"); await wait(2.6); check("рой всё за собой убрал: %d" % (Fx.world.get_child_count() - before), count("projectiles") == 0 and Fx.world.get_child_count() <= before)

# ------------------------------------------------------------ рывок на себя
func gust() -> float: return got(Hit.Kind.GUST)
func _pull() -> void:
	Kit.slots[0] = "wind_pull"
	for d: float in [6.0, 4.0, 2.0]:
		await fresh(d); duel.score.clear(); await cast("wind_pull"); await wait(0.9); var left := Field.flat(f.global_position - h.global_position).length()
		check("с %.0f м притянуло на %.2f м, урон %.0f, в счёте %s" % [d, left, gust(), duel.score.words("wind_pull")], left > 0.9 and left < 1.9 and near(gust(), Balance.PULL_DAMAGE) and duel.score.words("wind_pull") == "1 из 1" and own == 0.0)
	for q: Array in [[7.6, 0.0, false], [4.0, 26.0, true], [4.0, 50.0, false], [2.0, 150.0, false]]:
		await aside(q[0], q[1]); await cast("wind_pull"); await wait(0.6); turn = Vector3.ZERO; check("враг в %.1f м, в стороне на %.0f градусов: %.0f" % [q[0], q[1], gust()], (gust() > 0.0) == q[2])
	await fresh(5.0); f._set_act(Mage.Act.CHARGE); f._held.fireball = true; await cast("wind_pull"); await wait(0.2); check("сбил заряд врага", f.act != Mage.Act.CHARGE); await wait(0.6)
	await fresh(7.0); var b := Projectile.spawn(f, Projectile.Kind.BOLT, 0.0, chest_to(f, h)); var v0 := b.vel; act = "wind_pull"; await wait(0.22); act = ""; var slow := is_instance_valid(b) and b.vel.length() < v0.length() * 0.7; await wait(1.4)
	check("чужой снаряд вязнет (%s) и мимо: мне %.0f" % [slow, own], slow and own == 0.0)
	for mode in [1, 2]:
		await fresh(4.0); h.set_mode(mode as Mage.Mode); await cast("wind_pull"); await wait(0.4); check("рывок, режим %d: урон %.0f, горит %s, холод %.2f" % [mode, gust(), f.burn_left > 0.0, f.chill], (f.burn_left > 0.0) == (mode == 1) and (f.chill > 0.2) == (mode == 2))
	await fresh(5.0); fire_at(0.5); await cast("wind_pull"); await wait(0.8); check("протащило сквозь огненный столб: горит %s, урон %.0f" % [f.burn_left > 0.0, fire()], fire() > Balance.PULL_DAMAGE); await wait(1.0)
	await fresh(5.0); await wait(1.0); var before := Fx.world.get_child_count(); await cast("wind_pull"); await wait(1.6); check("рывок всё за собой убрал: %d" % (Fx.world.get_child_count() - before), Fx.world.get_child_count() <= before)
