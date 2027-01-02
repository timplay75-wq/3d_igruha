extends Node
## Бот с одним мана-снарядом, кулаками и одним зельем против шайки с дороги, в настоящей игре. Живой игрок обычно сильнее.
## godot --headless --fixed-fps 60 --path . res://tests/road_fight.tscn -- play band=ambush n=6 from=0. band=village: четверо и сильный рыцарь, band=outpost: аванпост
class Boltman extends CrowdBot:
	var hunts := false
	func think(it: Intent, dt: float) -> void:
		super(it, dt)
		if it.flame or it.fireball: it.flame = false; it.fireball = false; it.bolt = _target != null and mage.mana > 9.0
		if not hunts: return
		# в аванпосте врагов не видно за стенами: идём к ближайшему, пока между нами стена
		var live := foes.filter(func(f: Fighter) -> bool: return f.alive())
		if live.is_empty(): return
		live.sort_custom(func(a: Fighter, c: Fighter) -> bool: return a.global_position.distance_to(mage.global_position) < c.global_position.distance_to(mage.global_position))
		var at: Vector3 = live[0].global_position
		if at.distance_to(mage.global_position) < 10.0 and not Combat.wall_between(mage, mage.chest(), live[0].chest()): return
		var to := Place.now.toward(mage.global_position, at, mage.hit_radius(), 1.0) - mage.global_position
		it.move = Vector2(to.x, to.z).normalized(); it.bolt = false
func _ready() -> void:
	var id := "ambush"; var n := 6; var from := 0
	for s in OS.get_cmdline_user_args():
		if s.begins_with("band="): id = s.trim_prefix("band=")
		if s.begins_with("n="): n = int(s.trim_prefix("n="))
		if s.begins_with("from="): from = int(s.trim_prefix("from="))
	Duel.hurry = true; Purse.keeps = false
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate() as Duel; add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	duel.menu._play(); duel.journey._finish()
	var j := duel.journey; var h := duel.hero; var won := 0; var left := 0.0; var line := ""
	var rest := 2 if id == "ambush" else 4 if id == "village" else 3
	for i in n:
		seed(from + i + 1)
		j.bands.done = {camp = true, cart = true}
		if id != "ambush": j.bands.done["ambush"] = true
		if id == "village": j.bands.done["fire"] = true
		Story.stage = Story.Stage.ROAD; Story.potions = 1; j.rest = rest
		if id == "outpost":
			for q in OpenWorld.BANDS: if q.id != id: j.bands.done[q.id] = true
			Story.stage = Story.Stage.HOME; duel.homecoming._build(true); j.home_at = Wilds.CAMP; Story.taken.clear(); j.bands.done.erase(id)
			Kit.slots[4] = "shield"
		duel.play(false)
		var b := Boltman.new(); b.sips = true; b.hunts = id == "outpost"; h.set_brain(b)
		var band := j.bands.band(id)
		var foes: Array[Fighter] = band.foes.duplicate()
		if id == "village": foes.append_array(j.bands.band("village_chief").foes)
		b.foes.assign(foes); b.covers = duel.arena.covers
		h.reset(band.mid + (Vector3(-11.0, 0, 4.0) if id == "village" else Vector3(0, 0, 18.0) if id == "outpost" else Vector3(-5.0, 0, 1.0)), band.mid)
		var t := 0.0
		while t < 90.0 and h.alive() and not foes.all(func(f: Fighter) -> bool: return not f.alive()): await get_tree().physics_frame; t += 1.0 / Engine.physics_ticks_per_second; h.global_position.x = maxf(h.global_position.x, OpenWorld.GATE.x - 4.0) if id == "village" else h.global_position.x   # бот любит убегать до самой пещеры
		var yes := h.alive() and foes.all(func(f: Fighter) -> bool: return not f.alive())
		if yes: won += 1; left += h.hp
		line += " %s%d(%dс, врагов %d)" % ["+" if yes else "-", h.hp, t, foes.filter(func(f: Fighter) -> bool: return f.alive()).size()]
		for k in 5: await get_tree().physics_frame
	print("итог %s: побед %d из %d, здоровья в среднем %d;%s" % [id, won, n, left / maxi(won, 1), line])
	get_tree().quit()
