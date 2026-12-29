class_name MageSound
extends Node3D
## Звуки мага. Слушает те же сигналы, что и картинка.

var mage: Mage
var _charge: AudioStreamPlayer3D
var _flame: AudioStreamPlayer3D
var _drill: AudioStreamPlayer3D
var _was_flaming := false
var _full := false
var _sharp := false
var _walked := 0.0
var _last := Vector3.ZERO

func _ready() -> void:
	mage = get_parent() as Mage
	position.y = 1.0
	_charge = Sfx.loop("charge_loop", self)
	_flame = Sfx.loop("flame_loop", self)
	_drill = Sfx.loop("drill_loop", self)
	mage.act_started.connect(func(a: Mage.Act) -> void:
		if a == Mage.Act.PILLAR: _here("pillar_cast")
		elif a == Mage.Act.VORTEX: _here("vortex_cast")
		elif a == Mage.Act.DRINK: _here("drink")
		elif a == Mage.Act.CHARGE or a == Mage.Act.DRILL: _full = false; _sharp = false)
	mage.bolt_fired.connect(func(p: Projectile) -> void:
		_here("bolt", 0.0, 1.0 if mage.is_player else 0.86)
		p.burst.connect(func(at: Vector3, _n: Vector3, t: Fighter) -> void: Sfx.play("bolt_hit" if t else ("fizzle" if p.burnt else "bolt_wall"), at, -6.0 if p.burnt else 0.0)))
	mage.fireball_thrown.connect(func(p: Projectile) -> void:
		var c := p.charge
		_here("throw", lerpf(-5.0, 1.0, c), lerpf(1.2, 0.92, c))
		var l := Sfx.loop("fly_loop", p, lerpf(-6.0, 3.0, c))
		l.pitch_scale = lerpf(1.3, 0.85, c)
		p.burst.connect(func(at: Vector3, _n: Vector3, _t: Fighter) -> void:
			if p.eaten: Sfx.play("flame_start", at, 1.0, 0.8)
			elif c > 0.45 or p.boom > 1.0: Sfx.play("boom_big", at, lerpf(-3.0, 1.0, c), lerpf(1.18, 0.95, c))
			else: Sfx.play("boom_small", at, 0.0, lerpf(1.15, 0.95, c / 0.45))))
	mage.pillar_placed.connect(func(p: FirePillar) -> void:
		Sfx.play("pillar_warn", p.global_position, 0.0, 1.0, 0.0)
		p.erupted.connect(func() -> void:
			Sfx.play("pillar_burst", p.global_position)
			var l := Sfx.loop("ground_fire_loop", p, 0.0)
			var tw := l.create_tween()
			tw.tween_interval(p.burn - 0.3)
			tw.tween_property(l, "volume_db", -50.0, 0.9)
			tw.tween_callback(l.queue_free)))
	mage.blade_fired.connect(func(p: Projectile) -> void:
		var drill := p.kind == Projectile.Kind.DRILL
		if drill: _here("drill", lerpf(-5.0, 3.0, p.charge), lerpf(1.25, 0.95, p.charge))
		else: _here("wave" if p.kind == Projectile.Kind.WAVE else "blade", 0.0, 1.0 if mage.is_player else 0.9)
		p.caught_fire.connect(func() -> void: Sfx.play("flame_start", p.global_position, -2.0, 1.4))
		p.burst.connect(func(at: Vector3, n: Vector3, _t: Fighter) -> void: if p.kind != Projectile.Kind.BLADE and n != Vector3.UP: Sfx.play("bolt_wall", at, 3.0 if drill else 1.0, 0.6))
		p.parted.connect(func(rest: Projectile) -> void:
			Sfx.play("bolt_wall", p.global_position, 0.0, 0.75)
			rest.sliced.connect(func(m: Fighter) -> void: _cut(m, true)))
		p.sliced.connect(func(m: Fighter) -> void: _cut(m, p.kind != Projectile.Kind.BLADE)))
	mage.swept.connect(func(got: Array[Fighter], lit: bool) -> void:
		_here("sweep")
		if lit: _here("flame_start", -2.0, 1.4)
		for m in got: _cut(m, true))
	mage.rift_placed.connect(func(r: Rift) -> void:
		Sfx.play("rift_open", r.global_position)
		r.struck.connect(func(got: Array[Fighter]) -> void:
			Sfx.play("rift_cut", r.global_position, 2.0)
			if r.lit: Sfx.play("flame_start", r.global_position, -2.0, 1.4)
			for m in got: _cut(m, true)))
	mage.gusted.connect(func(waves: Array[Vector3]) -> void:
		_here("gust")
		if mage.gale() > 0: _here("flame_start", -1.0, 1.2)
		for w in waves: Sfx.play("pillar_burst", w, -4.0, 1.25))
	mage.vortex_placed.connect(func(v: Vortex) -> void:
		var l := Sfx.loop("vortex_loop", v, -4.0)
		var fire := Sfx.loop("flame_loop", v)
		var tick := Fx.Ticker.new()
		tick.each = func(_dt: float) -> void: fire.volume_linear = v.heat * 0.7; l.pitch_scale = 1.0 + 0.25 * v.heat
		v.add_child(tick)
		v.armed.connect(func() -> void: Sfx.play("storm_in", v.global_position, 2.0, 1.0, 0.0))
		v.boomed.connect(func(at: Vector3, _r: float) -> void: Sfx.play("storm_boom", at, 5.0))
		v.ended.connect(func() -> void:
			tick.queue_free()
			var tw := l.create_tween().set_parallel()
			for q in [l, fire]: tw.tween_property(q, "volume_linear", 0.0, 0.5)))
	mage.shield_raised.connect(func() -> void: _here("shield_up"))
	mage.shield_dropped.connect(func() -> void: _here("shield_down"))
	mage.shield_hit.connect(func(h: Hit) -> void: _here("shield_hit", -12.0 if h.drips() else 0.0))
	mage.shield_broken.connect(func(_h: Hit) -> void: _here("shield_break"))
	mage.punch_swung.connect(func(i: int) -> void:
		var w := mage.gear.weapon
		if w.fists() or w.blunt: _here("swing_strong" if i == 2 else "swing", 0.0, 1.0 if w.fists() or w.look == "stab" else 0.8)
		elif w.id == "greatsword": _here("sword_heavy", -1.0, 1.05)
		else: _here("sword", -4.0, 1.45 if w.look in ["stab", "pair"] else 1.25 if w.look == "thrust" else 1.12))
	mage.punch_landed.connect(func(m: Fighter, i: int) -> void:
		var w := mage.gear.weapon
		if w.fists() or w.blunt: Sfx.play("punch_strong" if i == 2 else "punch", m.chest())
		else: Sfx.play("sword_hit", m.chest(), 1.0 if i == 2 else -2.0, 1.3 if w.look in ["stab", "pair"] else 1.05)
		if w.mana[i] > 0.0 and mage.against(m): Sfx.play("bolt_hit", m.chest(), -9.0, 1.5))
	mage.slammed.connect(func(at: Vector3, _n: Vector3) -> void: Sfx.play("punch_strong", at, 3.0, 0.72); Sfx.play("bolt_wall", at, 2.0, 0.6))
	mage.stood.connect(func(_d: Vector3) -> void: _here("shield_hit", -6.0, 0.55))
	mage.dashed.connect(func(_d: Vector3) -> void: _here("dash"))
	mage.mana_dashed.connect(func() -> void: _here("shield_up", -5.0, 1.7))
	mage.healed.connect(func(_x: float) -> void: _here("heal"))
	mage.cast_broken.connect(func(_a: int) -> void: _here("fizzle"))
	mage.slowed.connect(func() -> void: _here("shield_down", 2.0, 0.6))
	mage.backfired.connect(func(power: float) -> void: _here("boom_small", 0.0, lerpf(1.1, 0.85, power)))
	mage.hurt.connect(func(h: Hit, dealt: float) -> void:
		if not h.drips(): _here("hurt", clampf(dealt / 8.0 - 4.0, -4.0, 3.0)))
	mage.died.connect(func(_h: Hit) -> void: _here("death"))
	mage.no_mana.connect(func(_s: int) -> void: if mage.is_player: Sfx.flat("no_mana"))

func _cut(m: Fighter, strong: bool) -> void:
	Sfx.play("blade_hit", m.chest(), 3.0 if strong else 0.0, 0.78 if strong else 1.0)

func _here(n: String, vol := 0.0, pitch := 1.0) -> void: Sfx.play(n, mage.chest(), vol, pitch)

func _process(dt: float) -> void:
	var c := mage.act == Mage.Act.CHARGE
	_charge.volume_linear = move_toward(_charge.volume_linear, lerpf(0.35, 1.25, mage.charge) if c else 0.0, dt * (5.0 if c else 9.0))
	if c: _charge.pitch_scale = lerpf(0.72, 1.45, mage.charge)
	var d := mage.act == Mage.Act.DRILL
	_drill.volume_linear = move_toward(_drill.volume_linear, lerpf(0.35, 1.3, mage.charge) if d else 0.0, dt * (5.0 if d else 14.0))
	if d: _drill.pitch_scale = lerpf(0.55, 1.9, mage.charge)
	if d and mage.charge >= Balance.DRILL_HEAVY_AT and not _sharp:
		_sharp = true
		_here("charge_ready", -9.0, 1.9)
	if (c or d) and mage.charge >= 0.999 and not _full:
		_full = true
		_here("charge_ready", 0.0, 1.35 if d else 1.0)
	_flame.volume_linear = move_toward(_flame.volume_linear, 1.0 if mage.flaming else 0.0, dt * (12.0 if mage.flaming else 7.0))
	if mage.flaming != _was_flaming:
		_was_flaming = mage.flaming
		_here("flame_start" if mage.flaming else "flame_end")
	# шаги: каждые 1.35 метра
	var at := mage.global_position
	if mage.act == Mage.Act.DASH or not mage.alive(): _walked = 0.6
	else: _walked += minf(at.distance_to(_last), 0.5)
	_last = at
	if _walked > 1.35:
		_walked = 0.0
		_here("step", 0.0 if mage.is_player else -3.0)
