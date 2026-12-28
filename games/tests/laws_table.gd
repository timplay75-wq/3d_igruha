extends "res://tests/bench.gd"
## Что бывает, когда одно встречает другое: таблица всех пар по строкам. Сама ничего не проверяет, нужна, чтобы сравнить до и после переделки правил:
## godot --headless --fixed-fps 120 --path . res://tests/laws_table.tscn > было.txt, потом то же после, и diff.
const K := Projectile.Kind
const FLY := {
	bolt = [K.BOLT, 0.0, 0], weak_ball = [K.FIREBALL, 0.25, 0], ball = [K.FIREBALL, 1.0, 0],
	blade = [K.BLADE, 0.0, 0], hot_blade = [K.BLADE, 0.0, 1], cold_blade = [K.BLADE, 0.0, -1], wave = [K.WAVE, 0.0, 0], hot_wave = [K.WAVE, 0.0, 1], cold_wave = [K.WAVE, 0.0, -1],
	drill = [K.DRILL, 1.0, 0], hot_drill = [K.DRILL, 1.0, 1], cold_drill = [K.DRILL, 1.0, -1],
	icicle = [K.SHARD, 0.3, -1], shackles = [K.SHARD, 0.9, -1], spark = [K.SHARD, 0.12, 1]}
const LIES := ["pillar", "fire_wall", "embers", "ring", "flame", "frost", "trace", "ice_wall", "chill", "vortex", "hot_vortex", "cold_vortex", "storm"]
func fly(who: Mage, id: String, from: Vector3, way: Vector3) -> Projectile:
	var q: Array = FLY[id]; var p: Projectile
	if q[0] == K.SHARD: p = Projectile.shard(who, "", {vel = way * 20.0, radius = 0.2, life = 2.0, damage = 9.0, chill = 0.3 if q[2] < 0 else 0.0, school = Spells.School.ICE if q[2] < 0 else Spells.School.FIRE, force = q[1]})
	else: p = Projectile.spawn(who, q[0], q[1], way); p.lit = q[2] > 0; p.iced = q[2] < 0; p.vel = way * 20.0; p.life = 2.0
	p.global_position = from
	return p
func say(p, log_: Array) -> String:
	if not is_instance_valid(p) or p.dead: return "погас" if log_.is_empty() or log_[0] else "взорвался %.1f" % log_[1]
	return "%s сила %.2f" % [["лёд", "-", "огонь"][(1 if p.lit else -1 if p.iced else 0) + 1] if p.cuts() else "летит", p.might()]
func hear(p: Projectile) -> Array:
	var out := []; p.burst.connect(func(_a: Vector3, _n: Vector3, _m: Fighter) -> void: out.append_array([p.eaten or p.kind != K.FIREBALL, p.blast()])); return out
func lay(id: String) -> Node:
	var at := Vector3(0, 0, 1)
	match id:
		"pillar": var z := FirePillar.spawn(f, at); z.age = Balance.PILLAR_DELAY; return z
		"fire_wall", "embers":
			var b := Burning.new(); b.a = at + Vector3(-2, 0, 0); b.b = at + Vector3(2, 0, 0); b.burn = 4.0; b.solid = id == "fire_wall"; b.flare = 5.0 if b.solid else 0.0; b.force = 0.65 if b.solid else 0.3; b.place(f, "", at); return b
		"ring": var r := RingWave.new(); r.radius = 6.0; r.place(f, "", at + Vector3(0, 0, -3)); r.go(); return r
		"frost": var s := FrostStrip.run(f, "frost"); s.done = s.long; return s
		"trace": return IceTrace.leave(f, at, 0.8, true)
		"ice_wall": return IceWall.raise(f, "ice_wall", at)
		"chill": return ChillRing.raise(f, "chill")
		"storm": var s := WindStorm.new(); s.place(f, "", f.global_position); s.spin = 1.0; return s
		"vortex", "hot_vortex", "cold_vortex":
			var v := Vortex.spawn(f, Vector3.BACK); v.global_position = at; v.vel = Vector3.BACK * 0.01; v.age = 1.0; v.heat = 0.6 if id == "hot_vortex" else 0.0; v.frost = 0.6 if id == "cold_vortex" else 0.0; return v
	return null
func how(n) -> String:
	if not is_instance_valid(n) or not (n.is_in_group("fields") or n.is_in_group("pillars") or n.is_in_group("vortexes")): return "нет"
	if n is FirePillar: return "%.1f" % n.time_left()
	if n is Burning: return "%.1f" % n.left()
	if n is Vortex: return "%s %.2f %.2f жить %.1f" % ["заряжен" if n.fuse >= 0.0 else "", n.heat, n.frost, n.life]
	if n is WindStorm: return "%.2f %.2f" % [n.heat, n.frost]
	if n is IceWall: return "%.0f" % n.hp
	if n is ChillRing: return "%.2f" % n.power
	if n is RingWave: return "дыр %d" % n.holes.size()
	return "%.1f" % n.life
func _ready() -> void:
	await open(Kit.FIRE)
	take_hands()
	h.endless_hp = true; f.endless_hp = true
	for a: String in FLY: for b: String in FLY:
		await fresh(14.0); var p := fly(h, a, Vector3(0, 0.95, 7), Vector3.FORWARD); var q := fly(f, b, Vector3(0, 0.95, 3), Vector3.BACK); var pl := hear(p); var ql := hear(q)
		await wait(0.2); print("%s > %s: %s | %s" % [a, b, say(p, pl), say(q, ql)])
	var hand := Hands.new(); hand.does = func(it: Intent) -> void: it.aim = h.chest(); it.flame = act == "его огнемёт"
	f.set_brain(hand)
	for a: String in FLY: for id: String in LIES:
		await fresh(12.0); f.endless_mana = true; seed(5); var n: Node = null
		if id == "flame": act = "его огнемёт"; await wait(0.7)
		else: n = lay(id); await wait(0.03 if id != "ice_wall" else 0.3)
		var start := 3.6 if id in ["ring", "chill", "storm", "flame"] else 4.0
		var p := fly(h, a, Vector3(0, 0.95, start), Vector3.FORWARD); var pl := hear(p); await wait(0.22)
		print("%s над %s: %s | %s" % [a, id, say(p, pl), "%.1f м" % f.flame_range() if id == "flame" else how(n)]); act = ""
	finish()
