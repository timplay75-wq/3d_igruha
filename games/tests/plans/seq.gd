extends RefCounted
## Сценарий одной строкой: tests/shoot.sh plan=res://tests/plans/seq.gd h=ice_wall@0*0.5,frost@1.5 f=fireball@0.6+1.2 at=...
## h что нажимает герой, f что нажимает враг: скилл@когда+сколько_держать*куда. Куда: доля пути до другого мага (1 в него самого, 0.5 посередине, 0 под себя).
## ice=foe|men|all кто заморожен с самого начала; cold=0.6 тогда не заморожены, а только в инее; fire=1 враги горят; mp=1 мана не кончается и никто не умирает
var plans := {}
func start(s: Node) -> void:
	for k in ["h", "f"]:
		plans[k] = []
		for q: String in (s.arg.get(k, "") as String).split(",", false):
			var r := RegEx.create_from_string("^(\\w+)@([\\d.]+)(?:\\+([\\d.]+))?(?:\\*([-\\d.]+))?$").search(q)
			plans[k].append({id = r.get_string(1), t = float(r.get_string(2)), hold = float(r.get_string(3)) if r.get_string(3) != "" else 0.1, to = float(r.get_string(4)) if r.get_string(4) != "" else 1.0})
	var ice: String = s.arg.get("ice", "")
	if ice == "" and not s.arg.has("fire"): return
	s.get_tree().create_timer(0.1, false).timeout.connect(func() -> void:
		for m: Fighter in s.duel.enemies():
			if ice == "foe" and m != s.duel.foe or ice == "men" and m == s.duel.foe: continue
			var h := Hit.make(Hit.Kind.FLAME if s.arg.has("fire") else Hit.Kind.ICE, 0.0, null, m.chest())
			h.breaks_cast = false; h.stagger = 0.0
			if s.arg.has("fire"): h.burns = true
			else: h.chill = float(s.arg.get("cold", "1")); h.freeze = 6.0 if h.chill >= 1.0 else 0.0
			m.take_hit(h))
func _press(s: Node, it: Intent, k: String, me: Mage, to: Mage) -> void:
	if s.arg.has("mp"): me.endless_mana = true; me.hp = maxf(me.hp, 60.0)
	var last := 1.0
	for q: Dictionary in plans[k]:
		if s.t < q.t - 0.05: break
		last = q.to          # прицел держим до следующего нажатия: скилл смотрит на него, когда рука ударит
		if s.t >= q.t and s.t < q.t + q.hold: it.set(q.id, true)
	if last != 1.0: it.ground = me.global_position.lerp(to.global_position, last); it.aim = it.ground + Vector3.UP * 0.9
func hero(s: Node, it: Intent) -> void: _press(s, it, "h", s.duel.hero, s.duel.foe)
func foe(s: Node, it: Intent) -> void: _press(s, it, "f", s.duel.foe, s.duel.hero)
