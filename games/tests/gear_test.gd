extends "res://tests/bench.gd"
## Оружие и вещи героя: урон, темп, дальность, прибавки. Без картинки:
## godot --headless --fixed-fps 120 --path . res://tests/gear_test.tscn
var swings := []; var lands := []
func near(a: float, b: float, e := 0.05) -> bool: return absf(a - b) <= e
func wear(ids: Array) -> void:
	Wardrobe.worn = {look = "guy"}
	for id: String in ids: Wardrobe.worn[Wardrobe.THINGS[id].place] = id
	h.equip()
func dead(d := 5.0) -> void: await fresh(d); h.endless_mana = false; f.shield = false
func _ready() -> void:
	await open(["bolt", "fireball", "flame", "pillar", "shield"]); take_hands()
	h.punch_swung.connect(func(_i: int) -> void: swings.append(h.clock)); h.punch_landed.connect(func(_m: Fighter, _i: int) -> void: lands.append(h.clock))
	_table()
	await _weapons(); await _reach(); await _stop_cast(); await _mana(); await _numbers(); await _school(); await _cost(); await _body(); await _capes(); await _off()
	Wardrobe.worn = {look = "guy"}; h.equip()
	finish()
func _table() -> void:
	for place: String in ["head", "body", "back", "wrists"]: check("%s: вещей %d" % [Wardrobe.PLACES[place], Wardrobe.of(place).size()], Wardrobe.of(place).size() == 8)
	var g := Gear.new(); var odd := []
	for id: String in Wardrobe.THINGS:
		var q: Dictionary = Wardrobe.THINGS[id]
		if q.place != "look" and not q.get("price", 0) is int or q.place != "look" and q.price <= 0: odd.append(id)
		for k: String in q.get("gives", {}): if not k in g or not Gear.SAYS.has(k): odd.append(id + "." + k)
		if q.place in ["head", "body", "back", "wrists", "right"] and Wardrobe.perk(id) == "": odd.append(id + ": без слов")
		print("     ", q.title, ": ", Wardrobe.perk(id))
	check("у всех вещей цена, слова и настоящие прибавки %s" % [odd], odd.is_empty())
func _weapons() -> void:
	for id: String in [""] + Balance.WEAPONS.keys():
		wear([id] if id != "" else []); var w := h.gear.weapon
		await dead(1.2); swings.clear(); act = "punch"; await wait(w.time * 2.0 + w.hit_at + 0.1); act = ""; await wait(0.6)
		var want := w.bite(0) + w.bite(1) + w.bite(2)
		var pace: float = swings[1] - swings[0] if swings.size() > 1 else 0.0
		check("%s: урон серии %.0f из %.0f, темп %.2f с" % [id if id != "" else "кулаки", got(Hit.Kind.PUNCH), want, pace], near(got(Hit.Kind.PUNCH), want) and near(pace, w.time, 0.03))
func _reach() -> void:
	for id: String in ["", "dagger", "sword", "spear"]:
		wear([id] if id != "" else []); var w := h.gear.weapon; var far := 0.0
		for d: float in [1.4, 1.6, 1.74, 2.0, 2.25, 2.6, 3.0, 3.6]:
			await dead(d); f.bound_left = 9.0; h.bound_left = 9.0; hits.clear(); h._start_punch(); h._push = Vector3.ZERO; await wait(0.3)
			if got(Hit.Kind.PUNCH) > 0.0: far = d
			elif d < w.reach: print("     мимо с ", d, " на деле ", h.global_position.distance_to(f.global_position), " ", Mage.Act.keys()[h.act])
		check("%s достаёт до %.2f м из %.2f" % [id, far, w.reach], far <= w.reach and far > w.reach - 0.5)
	wear(["spear"]); await dead(2.4); turn = Vector3(1.6, 0, 0); await wait(0.3); await cast("punch"); await wait(0.4); check("копьё мимо линии не бьёт", got(Hit.Kind.PUNCH) == 0.0); turn = Vector3.ZERO
	wear(["falchion"]); await dead(1.6); turn = Vector3(9.0, 0, 0); await wait(0.3); await cast("punch"); await wait(0.4); check("фальшион достаёт и сбоку", got(Hit.Kind.PUNCH) > 0.0); turn = Vector3.ZERO
func _stop_cast() -> void:
	for id: String in Balance.WEAPONS:
		wear([id]); await dead(1.3); f._set_act(Mage.Act.CHARGE); await cast("punch"); await wait(0.35)
		check("%s сбивает каст" % id, f.act != Mage.Act.CHARGE)
func _mana() -> void:
	wear(["staff"]); await dead(1.3); h.mana = 20.0; var t := h.clock; await cast("punch"); await wait(0.3); check("посох маны: за удар %.1f" % (h.mana - 20.0 - Balance.MANA_REGEN * (h.clock - t)), near(h.mana - 20.0 - Balance.MANA_REGEN * (h.clock - t), 5.0, 0.2))
	await dead(7.0); h.mana = 20.0; t = h.clock; await cast("punch"); await wait(0.3); check("мимо: маны не даёт", near(h.mana - 20.0, Balance.MANA_REGEN * (h.clock - t), 0.2))
func _numbers() -> void:
	wear(["helmet", "plate", "mana_rings"]); await dead(); check("шлем, кираса, браслеты: здоровье %.0f, мана %.0f" % [h.hp, h.mana], h.hp == 160.0 and h.mana == 130.0)
	h.hp = 130.0; wear([]); check("снял посреди боя: здоровье %.0f" % h.hp, h.hp == 100.0 and h.mana == 100.0); wear(["plate"]); check("надел обратно: само не лечит, %.0f" % h.hp, h.hp == 100.0 and h.hp_max == 135.0)
	wear(["hat", "mana_rings_green"]); await dead(); h.mana = 10.0; await wait(1.0); check("возврат маны %.1f в секунду" % (h.mana - 10.0), near(h.mana - 10.0, Balance.MANA_REGEN * 1.45, 0.3))
	wear(["plate_white"]); await dead(); h.hp = 10.0; check("зелий %d" % h.potions, h.potions == Balance.POTIONS + 1); await cast("potion"); await wait(1.3); check("зелье лечит %.1f" % (h.hp - 10.0), near(h.hp - 10.0, Balance.POTION_HEAL * 1.3))
	wear(["plate_green"]); await dead(); h.hp = 50.0; h._hurt_at = h.clock; await wait(3.5); var was := h.hp; await wait(2.5); check("лечит не сразу (%.1f), потом %.1f" % [was, h.hp], was == 50.0 and near(h.hp, 54.0, 0.3))
	wear(["bracers"]); await dead(1.2); await cast("punch"); await wait(0.3); check("наручи: кулак бьёт %.2f" % got(Hit.Kind.PUNCH), near(got(Hit.Kind.PUNCH), Balance.PUNCH_DAMAGE[0] * 1.25, 0.01))
	wear(["bracers_black", "sword"]); await dead(1.2); swings.clear(); act = "punch"; await wait(1.0); act = ""; check("наручи вора: меч раз в %.2f с" % (swings[1] - swings[0]), near(swings[1] - swings[0], 0.40 / 1.2, 0.03))
func _school() -> void:
	wear([]); await dead(); await cast("bolt"); await wait(0.6); var bare := got(Hit.Kind.BOLT)
	wear(["staff", "hat_red"]); await dead(); await cast("bolt"); await wait(0.6); check("посох: снаряд %.1f вместо %.1f, шляпа огня его не трогает" % [got(Hit.Kind.BOLT), bare], near(got(Hit.Kind.BOLT), bare * 1.1))
	check("огонь ×%.2f, ветер ×%.2f, лёд ×%.2f" % [h.power(Spells.School.FIRE), h.power(Spells.School.WIND), h.power(Spells.School.ICE)], near(h.power(Spells.School.FIRE), 1.3, 0.001) and near(h.power(Spells.School.WIND), 1.1, 0.001))
	await dead(1.3); await cast("punch"); await wait(0.3); check("сам удар посоха от этого не растёт: %.1f" % got(Hit.Kind.PUNCH), near(got(Hit.Kind.PUNCH), 6.0))
func _cost() -> void:
	wear(["wand"]); await dead(); h.mana = 50.0; await cast("bolt", 0.02); check("палочка: снаряд стоит %.2f" % h.skill_cost(Mage.Skill.BOLT), near(h.skill_cost(Mage.Skill.BOLT), Balance.BOLT_COST * 0.82, 0.01) and near(50.0 - h.mana, Balance.BOLT_COST * 0.82, 0.5))
	await dead(); h.mana = 100.0; var t := h.clock; act = "fireball"; await wait(Balance.FIREBALL_CHARGE + 0.02); var spent := 100.0 - h.mana + Balance.MANA_REGEN * (h.clock - t); act = ""
	print("     полный фаербол с палочкой: ", spent); check("полный фаербол дешевле", spent < 50.0 * 0.82 + 1.5 and spent > 50.0 * 0.82 - 4.0)
	await dead(); h.mana = 100.0; await cast("shield", 0.009); await wait(0.01); check("щит поднят за %.1f" % (100.0 - h.mana), h.shield and near(100.0 - h.mana, 8.0 * 0.82, 0.3))
	wear(["bracers_steel"]); await dead(); h.shield = true; h.mana = 80.0; h.take_hit(Hit.make(Hit.Kind.BOLT, 20.0, f, h.chest())); check("наручи стража: щит отдал %.1f" % (80.0 - h.mana), near(80.0 - h.mana, 20.0 * 1.1 * 0.7, 0.01))
	wear(["rings"]); await dead(); act = "fireball"; await wait(0.6); check("медные браслеты: заряд %.2f" % h.charge, near(h.charge, 0.6 * 1.15 / Balance.FIREBALL_CHARGE, 0.03)); act = ""
func _body() -> void:
	wear(["plate_black"]); await dead(); h.take_hit(Hit.make(Hit.Kind.BOLT, 20.0, f, h.chest())); check("чёрная кираса: дошло %.1f из 20" % own, near(own, 17.0))
	wear(["plate_red"]); await dead(); h.take_hit(Hit.make(Hit.Kind.FLAME, 20.0, f, h.chest())); check("кираса огня: дошло %.1f из 20" % own, near(own, 12.0))
	wear(["plate_blue"]); await dead(); var x := Hit.make(Hit.Kind.ICE, 1.0, f, h.chest()); x.chill = 0.6; h.take_hit(x); check("кираса льда: холода %.2f из 0,6" % h.chill, near(h.chill, 0.3, 0.02))
func _dash() -> float:
	var hh := h.brain as Hands; var was := hh.does; var from := h.global_position
	hh.does = func(it: Intent) -> void: it.aim = f.chest(); it.move = Vector2(1, 0); it.dash = h.act != Mage.Act.DASH
	await wait(0.03); hh.does = func(it: Intent) -> void: it.aim = f.chest()
	await wait(Balance.DASH_TIME + 0.02); hh.does = was
	return from.distance_to(h.global_position)
func _capes() -> void:
	wear([]); await dead(6.0); var plain: float = await _dash()
	wear(["cape_green"]); await dead(6.0); var long: float = await _dash(); check("плащ следопыта: рывок %.2f м вместо %.2f" % [long, plain], near(long / plain, 1.4, 0.12))
	wear(["cape"]); await dead(6.0); check("синий плащ: рывков %.0f" % h.dash_charges, h.dash_charges == 3.0)
	wear(["cape_gray"]); await dead(6.0); h.dash_charges = 0.0; await wait(1.0); check("плащ гонца: за секунду %.2f рывка" % h.dash_charges, near(h.dash_charges, 1.4 / Balance.DASH_RECHARGE, 0.02))
	wear(["cape_gold"]); await dead(6.0); h.mana = 20.0; var t := h.clock; await _dash(); check("плащ маны: +%.1f" % (h.mana - 20.0 - Balance.MANA_REGEN * (h.clock - t)), near(h.mana - 20.0 - Balance.MANA_REGEN * (h.clock - t), 8.0, 0.2))
	wear(["cape_sky"]); await dead(6.0); await _dash(); check("плащ ветра: бежит ×%.2f" % h.move_mult(), near(h.move_mult(), 1.3, 0.01)); await wait(1.5); check("и перестаёт", near(h.move_mult(), 1.0, 0.01))
	for id: String in ["cape_red", "cape_white"]:
		wear([id]); await dead(6.0); f.global_position = h.global_position + Vector3(1.2, 0, 0.7); await _dash()
		check("%s: горит %.1f, холод %.2f, урон %.1f" % [id, f.burn_left, f.chill, 100.0 - f.hp], (f.burn_left > 0.0) == (id == "cape_red") and (f.chill > 0.3) == (id == "cape_white"))
	wear(["cape_black", "dagger"]); await dead(1.2); h._ambush_until = h.clock + 1.0; act = "punch"; await wait(0.45); act = ""; check("плащ убийцы: первый удар вдвое, второй обычный: %.0f" % got(Hit.Kind.PUNCH), near(got(Hit.Kind.PUNCH), 15.0))
func _off() -> void:
	Balance.GEAR = false; wear(["sword", "plate"]); check("правило «только для вида»: здоровье %.0f, бьёт кулаками" % h.hp_max, h.hp_max == 100.0 and h.gear.weapon.fists()); Balance.GEAR = true
