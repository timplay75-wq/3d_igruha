extends "res://tests/bench.gd"
## Мана-рывок: сквозь что проходит, сколько стоит, какая клавиша его включает. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/mana_dash_test.tscn
const K := Projectile.Kind
var way := Vector2(0, -1); var ghosts := 0; var lacks := 0
func _ready() -> void:
	ReadyTree._read = true; ReadyTree._taken = ["mana_dash"]; ReadyTree.passives[0] = "mana_dash"; ReadyTree.way = ReadyTree.Way.SAME      # файл игрока не читаем и не трогаем
	await open(Kit.FIRE)
	h.mana_dashed.connect(func() -> void: ghosts += 1); h.no_mana.connect(func(s: int) -> void: if s == -1: lacks += 1)
	take_hands()
	var hands := h.brain as Hands; var base := hands.does
	hands.does = func(it: Intent) -> void: base.call(it); it.move = way
	await _through(); await _price()
	await _keys()
	finish()
func clean(dist := 9.0) -> void: await fresh(dist); await wait(0.5); h.mana = 60.0; own = 0.0; ghosts = 0; lacks = 0; f.global_position = Vector3(12, 0, -12)
func press(k: String) -> void: act = k; await get_tree().physics_frame; act = ""
func shot(kind: K, dist: float) -> Projectile:
	var p := Projectile.spawn(f, kind, 1.0, Vector3(0, 0, 1)); p.global_position = h.chest() + Vector3(0, 0, -dist); p.reset_physics_interpolation(); return p
func _through() -> void:
	for q: Array in [["мана-снаряд", K.BOLT, 2.6], ["полный фаербол", K.FIREBALL, 1.9], ["разрез", K.BLADE, 2.6]]:
		await clean(); shot(q[1], q[2]); await press("dash"); await wait(0.5); var plain := own
		await clean(); var p := shot(q[1], q[2]); await press("mana_dash"); await wait(0.16); var alive: bool = q[1] == K.BLADE or is_instance_valid(p) and p.global_position.z > h.global_position.z; await wait(0.4)
		check("%s навстречу: обычный рывок %.0f урона, мана-рывок %.0f, летит дальше" % [q[0], plain, own], plain > 0.0 and own == 0.0 and ghosts == 1 and alive)
	await clean(); await press("mana_dash"); await wait(0.05); var x := Hit.make(Hit.Kind.SWORD, 30.0, f, h.chest()); x.heavy = true; x.burns = true; x.poison = 3.0; x.freeze = 1.0; x.push = Vector3(9, 0, 0); var hp := h.hp; h.take_hit(x)
	check("меч, огонь, яд и мороз разом: ничего не пристало", h.hp == hp and h.burn_left == 0.0 and h.poison_left == 0.0 and not h.frozen() and h.act == Mage.Act.DASH)
	await wait(0.5); h.take_hit(Hit.make(Hit.Kind.SWORD, 30.0, f, h.chest())); check("рывок кончился, и удар снова ранит", h.hp < hp)
	await clean(); h.shield = true; await press("mana_dash"); await wait(0.03); var m := h.mana; h.take_hit(Hit.make(Hit.Kind.SWORD, 10.0, f, h.chest())); check("под щитом рывок ману сверх цены не тратит", h.mana == m and h.shield); h.shield = false
	await clean(); f.global_position = h.global_position + Vector3(0, 0, -3); f.mana_dashed.connect(func() -> void: ghosts += 10); check("у врага такого рывка нет", not f.ghostly())
func _price() -> void:
	await clean(); await press("mana_dash"); check("цена 10 маны и заряд: мана %.1f, зарядов %.2f" % [h.mana, h.dash_charges], absf(h.mana - 50.0) < 0.5 and h.dash_charges < 1.1)
	await clean(); h.mana = 4.0; await press("mana_dash"); await wait(0.1); check("маны мало, своя клавиша: рывка нет, экран об этом говорит", ghosts == 0 and lacks == 1 and h.dash_charges == 2.0)
	await clean(); h.dash_charges = 0.0; await press("mana_dash"); await wait(0.05); check("зарядов нет: мана цела", ghosts == 0 and h.mana >= 60.0)
## Настоящие клавиши: от нажатия до рывка.
func _keys() -> void:
	var b := PlayerBrain.new(); b.camera = duel.camera; h.set_brain(b); await wait(0.1)
	for q: Array in [["та же клавиша", ReadyTree.Way.SAME, KEY_SPACE, 60.0, 1, true], ["та же, но маны мало: обычный", ReadyTree.Way.SAME, KEY_SPACE, 4.0, 0, true],
		["своя клавиша, Shift", ReadyTree.Way.OWN, KEY_SHIFT, 60.0, 1, true], ["своя клавиша, а пробел обычный", ReadyTree.Way.OWN, KEY_SPACE, 60.0, 0, true],
		["та же клавиша, Shift молчит", ReadyTree.Way.SAME, KEY_SHIFT, 60.0, 0, false], ["снят с места", ReadyTree.Way.SAME, KEY_SPACE, 60.0, 0, true]]:
		ReadyTree.way = q[1]; ReadyTree.passives[0] = "" if q[0] == "снят с места" else "mana_dash"; await clean(); h.mana = q[3]
		key(q[2], true); await wait(0.1); key(q[2], false); await wait(0.1)
		check(q[0], ghosts == q[4] and (h.dash_charges < 2.0) == q[5])
	ReadyTree.way = ReadyTree.Way.SAME; ReadyTree._taken = []; await clean(); key(KEY_SPACE, true); await wait(0.1); key(KEY_SPACE, false)
	check("не взят в древе: рывок обычный и бесплатный", ghosts == 0 and h.mana >= 60.0 and h.dash_charges < 2.0)
