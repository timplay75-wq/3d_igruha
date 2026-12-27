extends RefCounted
## Холод на всех моделях рядком, лицом к камере: tests/shoot.sh plan=res://tests/plans/frozen.gd with=sword,shield,archer,heavy cold=0.6 at=0.6
## cold: 0..1 иней, 1 замёрзли; bind=1 ещё и ноги во льду; hot=1 вместо холода горят; crack=0.8 в этот миг лёд разбивают; gap метров между ними
func start(s: Node) -> void:
	var all: Array[Fighter] = [s.duel.hero]
	for m: Fighter in s.duel.enemies(): all.append(m)
	var gap := float(s.arg.get("gap", "1.7"))
	for i in all.size():
		var m := all[i]
		m.set_brain(Brain.new())
		m.global_position = Vector3((i - (all.size() - 1) * 0.5) * gap, 0, 0)
		m.yaw = 0.0
		m.reset_physics_interpolation()
	s.get_tree().create_timer(0.35, false).timeout.connect(func() -> void:
		for m in all:
			var h := Hit.make(Hit.Kind.ICE, 0.0, null, m.chest())
			h.chill = float(s.arg.get("cold", "1"))
			h.breaks_cast = false
			h.stagger = 0.0
			h.bind = 5.0 if s.arg.get("bind", "0") == "1" else 0.0
			h.freeze = 5.0 if h.chill >= 1.0 else 0.0
			m.take_hit(h))
	if s.arg.has("crack"): s.get_tree().create_timer(0.35 + float(s.arg.crack), false).timeout.connect(func() -> void:
		for m in all: var h := Hit.make(Hit.Kind.BLADE, 30.0, null, m.chest()); h.heavy = true; m.take_hit(h))
	s.duel.camera.set_process(false)
	var wide := all.size() * gap
	s.duel.camera.look_at_from_position(Vector3(0.0, 2.3, 1.6 + wide * 0.62), Vector3(0, 0.95, 0))
