extends Node
## Сколько врагов тянет процессор: настоящий бой без картинки, все дерутся разом, герой бессмертен. Печатает миллисекунды на шаг (в игре шагов 120 в секунду, предел 8.3).
## godot --headless --fixed-fps 120 --path . res://tests/horde.tscn -- n=40 mages=6 map=outpost
var n := 16; var mages := 2; var map := "outpost"
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		if kv[0] == "map": map = kv[1]
		else: set(kv[0], int(kv[1]))
	seed(1); Duel.hurry = true
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate() as Duel
	add_child(duel)
	for i in 10: await get_tree().process_frame
	Settings.map = map; Settings.posts = 0
	var kinds := Foes.LIST.keys(); var list: Array[Dictionary] = []
	for i in n: list.append(Roster.one("mage", 1 + i % 3, i % 5) if i < mages else Roster.one(kinds[i % kinds.size()]))
	Roster.list = list
	duel.start()
	if duel.state != Duel.State.FIGHT: duel._go()
	duel.hero.endless_hp = true
	if duel.siege.on: duel.siege.garrison.wake()
	for f in duel.team: f.endless_hp = true
	duel.hero.global_position = duel.arena.hold(Vector3(0, 0, 8) if map == "outpost" else duel.arena.hero_at)
	for i in 240: await get_tree().physics_frame
	var all := PackedFloat32Array()
	for i in 1200:
		var t := Time.get_ticks_usec(); await get_tree().physics_frame; all.append((Time.get_ticks_usec() - t) / 1000.0)
	all.sort()
	print("итог: %s, врагов %d, магов %d: в среднем %.1f мс, 99%% шагов до %.1f мс" % [map, duel.enemies().size(), mages, Array(all).reduce(func(a: float, b: float) -> float: return a + b, 0.0) / all.size(), all[int(all.size() * 0.99)]])
	get_tree().quit()
