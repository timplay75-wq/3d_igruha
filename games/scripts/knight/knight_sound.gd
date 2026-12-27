class_name KnightSound
extends Node3D
## Звуки рыцаря. Слушает те же сигналы, что и картинка.

const GLINT := {Knight.Act.CHOP: ["sword_ready", 0.0, 0.9], Knight.Act.LUNGE: ["sword_ready", -5.0, 1.25]}

@export var deep := 1.0                ## ниже единицы: голос и железо гуще

var knight: Knight
var _walked := 0.0
var _last := Vector3.ZERO
var _rang := false
var _creaked := false                 ## тетива уже скрипнула

func _ready() -> void:
	knight = get_parent() as Knight
	position.y = 1.0
	knight.act_started.connect(func(a: Knight.Act) -> void:
		_rang = false
		_creaked = false
		if a == Knight.Act.CHOP: _here("armor", 0.0, 0.85)
		elif a == Knight.Act.LUNGE or a == Knight.Act.BASH: _here("armor", -2.0, 1.1))
	knight.blow_fell.connect(func(a: Knight.Act) -> void:
		if a == Knight.Act.SHOT: return
		if a == Knight.Act.BASH: _here("sword_heavy", -4.0, 0.8); return
		_here("sword_heavy" if a == Knight.Act.CHOP else "sword", 0.0, 1.12 if a == Knight.Act.LUNGE else 1.0)
		if a == Knight.Act.CHOP: get_tree().create_timer(knight.blow(a).lasts, false).timeout.connect(func() -> void: Sfx.play("sword_ground", global_position + knight.facing() * 1.6)))
	knight.blow_landed.connect(func(m: Fighter, a: Knight.Act) -> void:
		if a == Knight.Act.BASH: Sfx.play("bash", m.chest()); return
		Sfx.play("sword_hit", m.chest(), 3.0 if a == Knight.Act.CHOP else -1.0, 0.85 if a == Knight.Act.CHOP else 1.0))
	knight.blow_broken.connect(func(_a: Knight.Act) -> void: _here("sword_broken"))
	knight.hurt.connect(func(h: Hit, _d: float) -> void: if not h.held and h.kind != Hit.Kind.BURN and h.kind != Hit.Kind.FLAME and h.kind != Hit.Kind.VORTEX: _here("armor_hit"))
	knight.slammed.connect(func(at: Vector3, _n: Vector3) -> void: Sfx.play("punch_strong", at, 1.0, 0.8))
	knight.died.connect(func(_h: Hit) -> void: _here("knight_death"))
	if knight is ShieldKnight:
		(knight as ShieldKnight).blocked.connect(func(h: Hit) -> void: if h.kind != Hit.Kind.FLAME: _here("guard"))
		(knight as ShieldKnight).opened.connect(func(_h: Hit) -> void: _here("guard_open"))
	if knight is Archer: (knight as Archer).loosed.connect(func(p: Arrow) -> void:
		_here("bow_shot")
		p.burst.connect(func(at: Vector3, _n: Vector3, m: Fighter) -> void: Sfx.play("fizzle" if p.burnt else "arrow_snap" if p.snapped or p.eaten else "arrow_hit" if m else "arrow_wall", at)))

func _here(n: String, vol := 0.0, pitch := 1.0) -> void: Sfx.play(n, global_position, vol, pitch * deep)

func _process(_dt: float) -> void:
	var a := knight.blow(knight.act) if knight.striking() else {}
	if not _rang and GLINT.has(knight.act) and knight.act_time > a.windup - a.lock:
		_rang = true
		var g: Array = GLINT[knight.act]
		_here(g[0], g[1], g[2])
	if knight.act == Knight.Act.SHOT and not _creaked and knight.act_time > ArcherVisual.NOCK: _creaked = true; _here("bow_draw")
	var d := knight.global_position.distance_to(_last)
	_last = knight.global_position
	if d > 1.0 or not knight.alive(): return
	_walked += d
	if _walked > 1.55 and not knight._darting():
		_walked = 0.0
		_here("knight_step", -2.0)
