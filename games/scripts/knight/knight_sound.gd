class_name KnightSound
extends Node3D
## Звуки рыцаря. Слушает те же сигналы, что и картинка.

const GLINT := {Knight.Act.CHOP: ["sword_ready", 0.0, 0.9], Knight.Act.LUNGE: ["sword_ready", -5.0, 1.25], Knight.Act.PIERCE: ["sword_ready", -2.0, 0.75], Knight.Act.THROW: ["sword_ready", 0.0, 0.8]}

@export var deep := 1.0                ## ниже единицы: голос и железо гуще

var knight: Knight
var _gob := false                     ## любой гоблин: свой голос и дерево вместо стали
var _voice := 1.6                      ## высота голоса гоблина
var _walked := 0.0
var _last := Vector3.ZERO
var _rang := false
var _creaked := false                 ## тетива уже скрипнула

func _ready() -> void:
	knight = get_parent() as Knight
	position.y = 1.0
	_gob = Foes.goblin(knight)
	if knight is GoblinArcher or knight is DaggerGoblin: _voice = 1.3
	if knight is Hobgoblin: _voice = 0.95
	knight.act_started.connect(func(a: Knight.Act) -> void:
		_rang = false
		_creaked = false
		if _gob:
			# взвизгивает перед прыжком
			if a == Knight.Act.LUNGE: _here("hurt", -5.0, _voice * 1.1)
			elif a == Knight.Act.HOP: _here("dash", -8.0, 1.3)
			elif a == Knight.Act.SPIN: _here("hurt", -1.0, _voice * 0.8)
			return
		if knight is Orc:
			if a in [Knight.Act.LUNGE, Knight.Act.FLURRY]: _here("hurt", 2.0, 0.62)
			elif a == Knight.Act.CUTS: _here("sword_ready", 0.0, 0.7)
			return
		if a == Knight.Act.CHOP: _here("armor", 0.0, 0.85)
		elif a == Knight.Act.HOP: _here("dash", -5.0, 0.9)
		elif a == Knight.Act.LUNGE or a == Knight.Act.BASH: _here("armor", -2.0, 1.1))
	knight.enraged.connect(func() -> void: get_tree().create_timer(randf() * 0.25, false).timeout.connect(func() -> void: _here("hurt", 1.0, _voice * 0.7)))
	knight.blow_fell.connect(func(a: Knight.Act) -> void:
		if a == Knight.Act.THROW: _here("throw", 2.0, 0.7); return
		if a in Knight.SHOTS: return
		if knight is Orc:
			if a == Knight.Act.LUNGE: _here("dash", 2.0, 0.6); return
			if a == Knight.Act.BASH: _here("swing_strong", 0.0, 0.8); return
		if knight is Thief: _here("swing", -2.0, 1.25); return
		if knight is DaggerGoblin: _here("swing", -1.0, 1.15 if a == Knight.Act.SWING else 0.9); return
		if _gob:
			if a != Knight.Act.SPIN: _here("swing_strong", -2.0, (1.1 if a == Knight.Act.SWING else 0.9) * (1.0 if _voice > 1.0 else 0.8))
			if a == Knight.Act.CHOP: get_tree().create_timer(knight.blow(a).lasts, false).timeout.connect(func() -> void: Sfx.play("punch_strong", global_position + knight.facing() * 1.6, 1.0, 0.6))
			return
		if a == Knight.Act.BASH: _here("sword_heavy", -4.0, 0.8); return
		_here("sword_heavy" if a == Knight.Act.CHOP else "sword", 0.0, 1.12 if a == Knight.Act.LUNGE else 1.0)
		if a == Knight.Act.CHOP: get_tree().create_timer(knight.blow(a).lasts, false).timeout.connect(func() -> void: Sfx.play("sword_ground", global_position + knight.facing() * 1.6)))
	knight.blow_landed.connect(func(m: Fighter, a: Knight.Act) -> void:
		if a == Knight.Act.BASH: Sfx.play("bash", m.chest()); return
		if _gob and not knight is DaggerGoblin: Sfx.play("punch" if a == Knight.Act.SWING else "punch_strong", m.chest(), 0.0, (1.1 if a == Knight.Act.SWING else 1.0) * (1.0 if _voice > 1.0 else 0.8)); return
		Sfx.play("sword_hit", m.chest(), 3.0 if a == Knight.Act.CHOP else -1.0, 0.85 if a == Knight.Act.CHOP else 1.0))
	knight.blow_broken.connect(func(_a: Knight.Act) -> void: _here("fizzle" if _gob else "sword_broken"))
	knight.hurt.connect(func(h: Hit, _d: float) -> void: if not h.held and not h.drips(): _here("hurt" if _gob or knight is Orc else "armor_hit", 0.0, _voice if _gob else 0.7 if knight is Orc else 1.0))
	knight.slammed.connect(func(at: Vector3, _n: Vector3) -> void: Sfx.play("punch_strong", at, 1.0, 0.8))
	knight.died.connect(func(_h: Hit) -> void: _here("death" if _gob else "knight_death", 0.0, _voice if _gob else 0.75 if knight is Orc else 1.0))
	if knight is ShieldKnight:
		(knight as ShieldKnight).blocked.connect(func(h: Hit) -> void: if h.kind != Hit.Kind.FLAME: _here("guard"))
		(knight as ShieldKnight).opened.connect(func(_h: Hit) -> void: _here("guard_open"))
	if knight is HammerKnight:
		(knight as HammerKnight).quaked.connect(func(at: Vector3) -> void: Sfx.play("crash", at, 2.0, 0.8); Sfx.play("boom_small", at, -3.0, 0.7))
		(knight as HammerKnight).swatted.connect(func(at: Vector3) -> void: Sfx.play("guard", at, 2.0, 0.8))
	if knight is Orc:
		var o := knight as Orc
		o.slammed_down.connect(func(at: Vector3) -> void: Sfx.play("crash", at, 2.0, 0.7); Sfx.play("sword_ground", at, 2.0, 0.7))
		o.carved.connect(func(i: int) -> void: _here("sword_heavy", 0.0, 1.15 - 0.1 * i))
	if knight is Thief: (knight as Thief).vanished.connect(func() -> void: _here("boom_small", -8.0, 1.5); _here("ice_steam", -4.0, 0.8))
	if knight is Hobgoblin: (knight as Hobgoblin).whirled.connect(func(n: int) -> void: if n % 3 == 0: _here("swing_strong", 0.0, 0.75))
	if knight.has_signal("loosed"): knight.connect("loosed", func(p: Arrow) -> void:
		if p is AirCut:
			_here("blade", 1.0, 0.75)
			p.burst.connect(func(at: Vector3, _n: Vector3, m: Fighter) -> void: Sfx.play("sword_hit" if m else "fizzle", at, 0.0 if m else -8.0, 1.0 if m else 1.4))
			return
		p.caught_fire.connect(func() -> void: Sfx.play("flame_start", p.global_position, -2.0, 1.2))
		if p.stone:
			_here("throw", -1.0, 1.3)
			p.burst.connect(func(at: Vector3, _n: Vector3, m: Fighter) -> void: Sfx.play("punch" if m else "arrow_wall", at, 0.0, 1.35 if m else 0.7))
			return
		if knight is Archer: _here("bow_shot", 2.0 if p.hard else 0.0, 0.75 if p.hard else 1.0)
		p.burst.connect(func(at: Vector3, _n: Vector3, m: Fighter) -> void: Sfx.play("fizzle" if p.burnt else "arrow_snap" if p.snapped or p.eaten else "arrow_hit" if m else "arrow_wall", at, 4.0 if p.hard else 0.0, 0.75 if p.hard else 1.0)))

func _here(n: String, vol := 0.0, pitch := 1.0) -> void: Sfx.play(n, global_position, vol, pitch * deep)

func _process(_dt: float) -> void:
	var a := knight.blow(knight.act) if knight.striking() else {}
	if not _rang and GLINT.has(knight.act) and knight.act_time > a.windup - a.lock:
		_rang = true
		var g: Array = GLINT[knight.act]
		_here(g[0], g[1], g[2])
	if knight is Archer and not knight is StoneGoblin and knight.aiming() and not _creaked and knight.act_time > ArcherVisual.NOCK: _creaked = true; _here("bow_draw", 2.0 if knight.act == Knight.Act.PIERCE else 0.0, 0.55 if knight.act == Knight.Act.PIERCE else 1.0)
	var d := knight.global_position.distance_to(_last)
	_last = knight.global_position
	if d > 1.0 or not knight.alive(): return
	_walked += d
	if _walked > 1.55 and not knight._darting():
		_walked = 0.0
		if _gob: _here("step", -3.0 if _voice > 1.0 else 1.0, 1.25 if _voice > 1.0 else 0.75)
		else: _here("knight_step", -2.0)
