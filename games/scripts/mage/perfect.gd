class_name Perfect
extends RefCounted
## Вовремя нажатый щит и рывок. Считается только для героя: враги за точность ничего не получают.
## Щит: удар пришёлся в первые доли секунды после того, как щит поднят. Держит любой силы, а снаряды летят назад.
## Рывок: в миг нажатия прикидываем, что вот-вот попало бы туда, где герой стоял. Срок вышел, а его не задело: уход удался.

enum Kind { SHIELD, DODGE }

var me: Mage
var _pressed_at := -9.0
var _open_until := -9.0               ## до этого мига щит идеальный
var _paid := false                    ## за один щит награда одна, сколько бы ударов он ни принял
var _escapes_at := INF                ## когда удар придёт в пустое место
var _dodged_at := -9.0
var _rush_until := -9.0

func _init(who: Mage) -> void: me = who

func reset() -> void:
	_pressed_at = -9.0; _open_until = -9.0; _escapes_at = INF; _dodged_at = -9.0; _rush_until = -9.0

# ------------------------------------------------------------ щит
## Щит подняли. Если его только что уже поднимали, это не точность, а частое нажатие.
func raised() -> void:
	_paid = false
	_open_until = me.clock + Balance.PERFECT_SHIELD if me.is_player and me.clock - _pressed_at >= Balance.PERFECT_REST else -9.0
	_pressed_at = me.clock

func _open() -> bool: return me.shield and Balance.PERFECT_SHIELD > 0.0 and me.clock <= _open_until

## Держит ли идеальный щит этот удар. Струя, луч и вихрь бьют без конца, их вовремя не поймать.
func holds(h: Hit) -> bool:
	if not _open() or h.source == me or h.drips() or h.kind == Hit.Kind.SLAM: return false
	_reward(h.pos)
	return true

## Отправит ли он этот снаряд назад. Что ломает обычный щит, то идеальный только держит.
func returns(p: Projectile) -> bool:
	if not Balance.PERFECT_RETURNS or not _open() or p.cuts() or not me.against(p.source): return false
	var k := (p.source as Mage).power(p.school) if p.source is Mage else 1.0
	if p.heavy or k * (Balance.fireball_damage(p.charge) if p.kind == Projectile.Kind.FIREBALL else p.damage) >= Balance.SHIELD_BREAK_AT: return false
	_reward(p.global_position)
	return true

func _reward(at: Vector3) -> void:
	if _paid: return
	_paid = true
	if Balance.PERFECT_MANA > 0.0: me.gain(me.skill_cost(Mage.Skill.SHIELD) + Balance.PERFECT_MANA)
	me.perfected.emit(Kind.SHIELD, at)

# ------------------------------------------------------------ рывок
## ghost: рывок из маны. Тогда мимо пройдёт каждый удар, который пришёлся бы на время неуязвимости: иначе долгий выпад догонял бы сразу после неё.
func dashed(ghost := false) -> void:
	if ghost: _slip(Balance.DASH_TIME + Balance.MANA_DASH_AFTER)
	if not me.is_player or Balance.PERFECT_DODGE <= 0.0 or me.clock - _dodged_at < Balance.PERFECT_REST: return
	var t := _threat(me.global_position, Balance.PERFECT_DODGE)
	if t < INF: _escapes_at = me.clock + t + 0.03; _slip(Balance.PERFECT_DODGE)

## Клинки, что вот-вот попали бы, проходят мимо, в какую бы сторону герой ни рванул. Следующий удар того же врага бьёт как обычно.
func _slip(soon: float) -> void:
	for f in Combat.fighters(me):
		if f is Knight and me.against(f) and f.alive() and not f.frozen() and (f as Knight).strikes_in(me) <= soon: (f as Knight).miss(me)

## Его всё-таки задело, хоть и в щит.
func touched(h: Hit) -> void: if h.kind != Hit.Kind.BURN and not h.drips(): _escapes_at = INF

func tick() -> void:
	if me.clock < _escapes_at: return
	_escapes_at = INF
	_dodged_at = me.clock
	me.dash_charges = minf(me.dash_max(), me.dash_charges + Balance.DODGE_DASH)
	me.gain(Balance.DODGE_MANA)
	_rush_until = me.clock + Balance.DODGE_RUSH_TIME
	me.perfected.emit(Kind.DODGE, me.chest())

## Во сколько раз быстрее ходит после удачного рывка.
func rush() -> float: return Balance.DODGE_RUSH if me.clock < _rush_until else 1.0

## Через сколько секунд в точку spot попадёт ближайший чужой удар. INF: за soon секунд не попадёт никакой.
func _threat(spot: Vector3, soon: float) -> float:
	var best := INF
	var body := me.hit_radius()
	var chest := spot + Vector3.UP * Balance.CHEST
	var tree := me.get_tree()
	for n in tree.get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p.dead or not me.against(p.source): continue
		var t := p.reaches_in(spot, body, soon)
		if t < best and not Combat.wall_between(me, p.global_position, chest): best = t
	for n in tree.get_nodes_in_group("pillars"):
		var z := n as FirePillar
		if not z.fired and me.against(z.source) and Field.gap(z.global_position, spot, spot) < z.radius + body: best = minf(best, z.time_to_burst())
	for n in tree.get_nodes_in_group("rifts"):
		var r := n as Rift
		if not r.fired and me.against(r.source) and r.gap(spot) < Balance.RIFT_THICK + body: best = minf(best, r.time_to_burst())
	for q in Combat.fields(me):
		var m := q as MeteorFall
		if m and not m.down and me.against(m.source) and Field.gap(m.global_position, spot, spot) < m.radius + body: best = minf(best, m.left())
	for v in Combat.vortexes(me):
		if v.fuse >= 0.0 and me.against(v.bomber) and Field.gap(v.global_position, spot, spot) < v.boom_radius() + body: best = minf(best, v.fuse)
	for f in Combat.fighters(me):
		if not me.against(f) or not f.alive() or f.frozen(): continue
		if f is Knight: best = minf(best, (f as Knight).strikes_in(me))
		elif f is Mage: best = minf(best, (f as Mage).strikes_in(me))
	return maxf(best, 0.0) if best <= soon else INF
