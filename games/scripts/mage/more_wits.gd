class_name MoreWits
extends RefCounted
## Голова мага для новых скиллов огня и ветра: когда за какой браться, куда встать, как довести и что бросить следом.
## AIBrain спрашивает её так же, как IceWits про лёд. Скиллы те же, что у героя, маг только «нажимает кнопки».
##
## Здесь же то, что маг делает с чужой магией (насколько умеет, решает AILevel.reads: ученик не умеет вовсе):
##   answer   снаряд героя летит: разрезать, увести вбок, закрутить ураганом. А свой заряженный шар отпустить навстречу слабому разрезу, пусть тот его раздует
##   weigh    ветер сквозь огонь на земле загорится, вихрь героя рядом с ним самим можно взорвать, скованного бить тяжёлым

const P := AIBrain.Plan
const ID := {P.SWARM: "fire_swarm", P.FIREWALL: "fire_wall", P.METEOR: "meteor", P.RING: "fire_ring", P.PHOENIX: "phoenix",
	P.DRILL: "drill", P.SWEEP: "sweep", P.RIFT: "rift", P.WAVE: "wave", P.FAN: "blade_fan", P.STEP: "wind_step", P.PULL: "wind_pull", P.HURRICANE: "hurricane"}
## Каст тех, у кого нет своего файла.
const ACT := {P.DRILL: Mage.Act.DRILL, P.SWEEP: Mage.Act.SWEEP, P.RIFT: Mage.Act.RIFT, P.WAVE: Mage.Act.WAVE}
## Что само просится следом. Берёт первое из того, что умеет, на что хватает маны и до чего достаёт.
const FOLLOW := {
	P.GUST: [P.BLADE, P.WAVE],
	P.PULL: [P.HURRICANE, P.RING, P.SWEEP, P.BREATH, P.FLAME, P.FAN, P.MELEE],
	P.STEP: [P.SWEEP, P.RING, P.HURRICANE, P.FAN],
	P.PHOENIX: [P.RING, P.SWEEP],
	P.FIREWALL: [P.GUST, P.BLADE, P.WAVE, P.METEOR, P.SWARM, P.FIREBALL],
	P.SWARM: [P.METEOR, P.PILLAR],
	P.RIFT: [P.BLADE, P.WAVE],
	P.VORTEX: [P.BEAM, P.GUST, P.DRILL],
	P.SHACKLES: [P.DRILL, P.HAIL, P.WAVE, P.RIFT],
	P.SPIKES: [P.DRILL, P.RIFT, P.WAVE],
	P.FROST: [P.PULL, P.BLADE, P.WAVE],
	P.BREATH: [P.SHATTER],
	P.PILLAR: [P.PULL],
}
## Докуда достаёт.
const REACH := {P.GUST: 4.2, P.BLADE: 6.6, P.WAVE: 7.4, P.RING: 4.6, P.SWEEP: 4.1, P.BREATH: 4.0, P.FLAME: 5.0, P.FAN: 5.2, P.MELEE: 2.6, P.HURRICANE: 3.4, P.PULL: 6.1,
	P.PHOENIX: 6.4, P.STEP: 7.2, P.METEOR: 13.0, P.FIREWALL: 9.5, P.RIFT: 9.5, P.BEAM: 8.0, P.HAIL: 11.0, P.SHATTER: 5.0}
const FIRE_HERE := [P.FIREBALL, P.FLAME]          ## чем зажечь вихрь
const HEAVY := {P.METEOR: 0.9, P.DRILL: 0.8, P.WAVE: 0.45, P.RIFT: 0.45, P.FIREBALL: 0.45, P.HURRICANE: 0.3, P.PILLAR: 0.3, P.PULL: -0.3, P.GUST: -0.3}   ## насколько охотнее по тому, кто скован

var b: AIBrain
var mage: Mage
var _went := false                    ## в этом плане каст уже начат
var _want := 1.0                      ## до какой раскрутки ведёт сверло
var _for := 1.5                       ## сколько держит ураган
var _windy := false                   ## видел в этом бою, что враг бьёт ветром
var _switch := 0.0                    ## когда снова подумать о режиме
var _calm := 0.0                      ## и сколько враг далеко

func _init(brain: AIBrain, who: Mage) -> void:
	b = brain
	mage = who

static func has(p: int) -> bool: return ID.has(p)
## Подпускает к себе вплотную: ни напор, ни рыцари перед ним на расстояние уже не влияют.
static func close(p: int) -> bool: return p in [P.RING, P.SWEEP, P.HURRICANE, P.FAN]

func price(p: int) -> float:
	match p:
		P.DRILL: return 36.0
		P.HURRICANE: return 40.0
	return mage.skill_cost(Kit.SKILLS[ID[p]][Kit.SKILL]) + 1.0

func _knows(p: int) -> bool: return b.knows.has(p)
func _size(p: int) -> float: return mage.size(Spells.School.FIRE) if p in [P.RING, P.METEOR, P.FIREWALL] else 1.0
func _burning_wall() -> bool: return Combat.fields(mage).any(func(q: Field) -> bool: return q.source == mage and q.skill == "fire_wall" and q.burns_for() > 0.8)
## Есть ли у него ветер, которому нужен огонь или лёд на дороге.
func _wind() -> bool: return [P.BLADE, P.WAVE, P.GUST, P.FAN].any(_knows)

# ================================================================ каждый тик: режим и холод вокруг
func tick(it: Intent, dt: float) -> void:
	if b._seen.los and b._seen.act in [Mage.Act.BLADE, Mage.Act.WAVE]: _windy = true
	_calm = _calm + dt if b._foe_dist() > 6.5 else 0.0
	_switch -= dt
	if _switch > 0.0 or mage.act == Mage.Act.STAGGER: return
	_switch = b._rng.randf_range(0.5, 1.1)
	for id: String in b.lvl.kit:
		if not id in ["fire_mode", "ice_mode", "chill"]: continue
		var is_on := mage.spell(id).on()
		var flip := false
		if id in ["fire_mode", "ice_mode"]:
			# режим пьёт ману: включает, когда её много и враг перед глазами, а копит всегда без него
			if is_on: flip = mage.mana < 14.0 and b.plan == P.RECOVER or b._lost > 3.0
			else: flip = mage.mana > 66.0 and b._seen.los and b._foe_dist() < 14.0 and b._rng.randf() < 0.5
		elif id == "chill":
			if is_on: flip = _calm > 1.5 or mage.mana < 18.0
			else: flip = mage.mana > 48.0 and b._foe_dist() < Balance.CHILL_RADIUS + 0.8 and b._rng.randf() < 0.4 + 0.5 * b.lvl.punish
		if flip: it.set(id, true)

# ================================================================ за что взяться
func weigh(u: Dictionary, d: float, push: float, boost: float) -> void:
	var los := b._seen.los
	var fresh := b._lost < 1.3
	var punish := b.lvl.punish
	var reads := b.lvl.reads
	var busy := 1.0 if b._foe_busy() else 0.0
	var shield := 1.0 if b._seen.shield else 0.0
	var slow := b._chosen_slow()
	var under := 1.0 if b._incoming() > 0 else 0.0
	var near := 0.45 + 0.75 * push                               # охота лезть вплотную
	var closing := clampf(-b._flat(b._seen.vel).dot(b._flat(b._last_pos - mage.global_position).normalized()) / Balance.SPEED, 0.0, 1.0) if los else 0.0
	var leap := Balance.DASH_DISTANCE if b.lvl.nimble and mage.dash_charges >= 2.0 else 0.0
	if fresh and b._shown:
		u[P.METEOR] = (0.38 if d > 6.5 and d < 14.0 else 0.18 if d > 4.5 else 0.05) + slow * 0.45 * punish + shield * 0.3 + boost * 0.3 + (0.15 if not los else 0.0) - under * 0.25
		# у героя ветер: сквозь стену огня его разрезы прилетят горящими
		if d < 10.5: u[P.FIREWALL] = -0.2 if _burning_wall() else (0.34 if d > 3.0 else 0.12) - (0.18 * reads if _windy else 0.0) + closing * 0.35 * punish + (0.2 * b.lvl.combo if _wind() else 0.0) + (0.15 if mage.hp < 45.0 else 0.0)
		if d < Balance.RIFT_REACH + 0.5: u[P.RIFT] = 0.40 + slow * 0.3 * punish + shield * 0.25 + busy * 0.35 * punish + 0.08 * push
	if los:
		u[P.SWARM] = (0.42 if d > 4.0 and d < 15.0 else 0.18) + 0.10 * push + busy * 0.35 * punish - shield * 0.2
		u[P.WAVE] = ((0.46 if d < 6.5 else 0.25) if d < 9.0 else 0.0) + 0.15 * push + busy * 0.4 * punish - shield * 0.1 + boost * 0.15
		u[P.FAN] = ((0.55 if d < 4.6 else 0.22) if d < 6.0 + leap else 0.0) + 0.15 * push + busy * 0.4 * punish - shield * 0.2
		u[P.SWEEP] = (0.85 * near if d < 3.8 else 0.42 * near if d < 5.5 + leap else 0.0) + (busy * 0.5 * punish + shield * 0.3 if d < 5.0 else 0.0)
		u[P.RING] = (0.80 * near if d < 4.4 else 0.25 * near if d < 6.0 else 0.0) + (busy * 0.25 * punish + shield * 0.25 + (0.2 if d < 2.6 else 0.0) if d < 4.4 else 0.0)
		u[P.HURRICANE] = (0.85 * near if d < 3.2 else 0.30 * near if d < 5.5 + leap else 0.0) + (0.25 * under if d < 5.0 else 0.0)
		u[P.DRILL] = (0.40 if d > 5.0 else 0.12) + slow * 0.3 * punish + shield * 0.3 * punish - under * 0.25 - closing * 0.1
		if d > 2.4 and d < 6.8: u[P.PHOENIX] = 0.34 + 0.25 * push + shield * 0.3 + busy * 0.4 * punish - (0.25 if mage.hp < 35.0 else 0.0)
		if d > 3.2 and d < 7.6: u[P.STEP] = (0.36 if _next(P.STEP) != P.NONE else 0.10) + 0.15 * push + busy * 0.3 * punish
		if d > 2.6 and d < 7.4: u[P.PULL] = ((0.62 if _next(P.PULL) not in [P.NONE, P.MELEE] else 0.22) + 0.15 * push + busy * 0.35 * punish) * (0.35 if b.foe.braced() else 1.0)
	_read(u, d, los)
	if not b._spares(): return
	var at := b._last_pos
	var me := mage.global_position
	for p: int in {P.WAVE: 1.9, P.DRILL: 0.45, P.PHOENIX: 0.9, P.STEP: 1.0, P.SWARM: 0.3}: if u.has(p) and b._own_on_way(me, at, {P.WAVE: 1.9, P.DRILL: 0.45, P.PHOENIX: 0.9, P.STEP: 1.0, P.SWARM: 0.3}[p]): u[p] *= 0.35
	if u.has(P.METEOR) and b._own_at(at, Balance.METEOR_RADIUS * _size(P.METEOR) + 0.4): u[P.METEOR] *= 0.15
	if u.has(P.FIREWALL) and b._own_at(at, 2.2): u[P.FIREWALL] *= 0.3
	if u.has(P.RIFT) and b._own_at(at, 1.6): u[P.RIFT] *= 0.4
	if u.has(P.RING) and b._own_at(me, Balance.FIRERING_RADIUS * _size(P.RING)): u[P.RING] *= 0.25
	if u.has(P.HURRICANE) and b._own_at(me, Balance.HURRICANE_RADIUS_FULL): u[P.HURRICANE] *= 0.3
	if u.has(P.SWEEP) and b._own_near(Balance.SWEEP_RANGE, Balance.SWEEP_ANGLE): u[P.SWEEP] *= 0.35
	if u.has(P.FAN) and b._own_near(Balance.BLADE_FAN_RANGE, 45.0): u[P.FAN] *= 0.3
	if u.has(P.PULL) and b._own_near(Balance.PULL_RANGE, Balance.PULL_ANGLE): u[P.PULL] *= 0.4

## Что лежит на поле и чем это выгодно. Чьё оно, неважно: огонь героя зажжёт и чужой ветер.
func _read(u: Dictionary, d: float, los: bool) -> void:
	var reads := b.lvl.reads
	if reads <= 0.0: return
	var me := mage.global_position
	if los and d < 9.0:
		if Balance.WIND_FEEDS_FIRE and mage.mode != Mage.Mode.ICE and Combat.fire_across(mage, me, b._last_pos):
			for p: int in [P.BLADE, P.WAVE, P.FAN, P.DRILL]: if u.has(p): u[p] += 0.35 * reads
			for p: int in [P.ICICLE, P.SHACKLES, P.FROST]: if u.has(p): u[p] -= 0.25 * reads       # лёд в огне растает
		elif Balance.WIND_TAKES_ICE and mage.mode != Mage.Mode.FIRE and Combat.ice_across(mage, me, b._last_pos, 0.5, false):
			for p: int in [P.BLADE, P.WAVE, P.FAN, P.DRILL]: if u.has(p): u[p] += 0.25 * reads
	# скован, заморожен или оглушён: самое время для тяжёлого
	if b.ice._stuck() or b._seen.act == Mage.Act.STAGGER:
		for p: int in HEAVY: if u.has(p): u[p] += HEAVY[p] * reads
	# вихрь героя идёт на меня: отдать его назад
	var v := _his_vortex(3.8)
	if v and u.has(P.GUST): u[P.GUST] = maxf(u[P.GUST], 0.0) + 0.7 * reads

## Чужой вихрь рядом, который можно сдуть в сторону врага.
func _his_vortex(far: float) -> Vortex:
	var way := b._flat(b._last_pos - mage.global_position)
	for v in Combat.vortexes(mage):
		var to := b._flat(v.global_position - mage.global_position)
		if v.source != mage and mage.against(v.source) and v.fuse < 0.0 and to.length() < far + v.radius() and rad_to_deg(way.angle_to(to)) < Balance.GUST_ANGLE: return v
	return null

# ================================================================ ответ на снаряд героя
## Один раз на каждый снаряд решает, можно ли его уничтожить или взять себе. Да, если кнопка нажата.
func answer(it: Intent) -> bool:
	if b.lvl.reads <= 0.0: return false
	for id: int in b._threats:
		var t: AIBrain.Threat = b._threats[id]
		if t.answered or not t.react or t.dash_checked or b._now < t.notice_at or not is_instance_valid(t.node) or not t.node is Projectile: continue
		var pr := t.node as Projectile
		if pr.dead or not mage.against(pr.source): continue
		var way := b._flat(pr.global_position - mage.global_position)
		var gap := way.length()
		var speed := pr.vel.length()
		if b._projectile_danger(pr, mage.global_position, Vector3.ZERO) <= 0.0: continue
		# держу заряженный шар, а он режет слабее, чем я зарядил: пусть его ветер раздует мой огонь
		if mage.act == Mage.Act.CHARGE and pr.cuts() and pr.heat() == 0 and Balance.WIND_BALL in [0, 2]:
			t.answered = true
			if mage.charge > 0.35 and gap > 2.0 and mage.act_time > Balance.FIREBALL_MIN and Laws.contest(pr.might(), Balance.BALL_MIGHT + mage.charge) < 0 and b._rng.randf() < b.lvl.reads:
				it.fireball = false
				b._end_plan(0.2)
				return true
			continue
		if mage.act != Mage.Act.NONE or gap / speed > 0.75: continue
		var how := _counter(pr, gap, speed)
		if how == "": continue
		if rad_to_deg(mage.facing().angle_to(way)) > (28.0 if how == "wind_pull" else 12.0 if how in ["blade", "wave"] else 180.0): continue
		t.answered = true
		if b._rng.randf() > b.lvl.reads * (0.85 if t.big else 0.4): continue
		t.dash_checked = true
		it.set(how, true)
		if how == "hurricane": b._begin(P.HURRICANE); _for = maxf(0.7, gap / speed + 0.5)
		return true
	return false

func _counter(pr: Projectile, gap: float, speed: float) -> String:
	var mana := mage.mana
	var ball := pr.form() == Laws.Form.BALL
	if ball and pr.heat() > 0 and mage.gale() == 0:
		# где они встретятся и достанет ли меня взрыв
		for q: Array in [["blade", P.BLADE, Balance.BLADE_MIGHT, Balance.BLADE_WINDUP, Balance.BLADE_SPEED, Balance.BLADE_COST], ["wave", P.WAVE, Balance.WAVE_MIGHT, Balance.WAVE_WINDUP, Balance.WAVE_SPEED, Balance.WAVE_COST]]:
			if not _knows(q[1]) or mana < q[5] + 2.0: continue
			var meets: float = (gap - speed * q[3]) * q[4] / (q[4] + speed)
			var ends := Laws.contest(q[2], pr.might())
			if meets < 1.0 or ends < 0: continue
			if ends > 0 or meets > pr.blast() * Balance.CLASH_SIZE + 0.7: return q[0]
		if _knows(P.SWEEP) and mana > Balance.SWEEP_COST and Laws.contest(Balance.SLASH_MIGHT, pr.might()) > 0 and gap - speed * Balance.SWEEP_WINDUP < Balance.SWEEP_RANGE and gap > speed * Balance.SWEEP_WINDUP + 0.6: return "sweep"
	elif not ball and not pr.cuts() and mana > 45.0 and _knows(P.BLADE) and gap > 3.0 + speed * Balance.BLADE_WINDUP: return "blade"          # разрез срубит снаряд и полетит дальше
	if pr.cuts() or mana < 24.0: return ""
	if ball and Balance.HURRICANE_EATS and _knows(P.HURRICANE) and gap / speed < 0.5: return "hurricane"
	if _knows(P.PULL) and gap < Balance.PULL_RANGE + speed * Balance.PULL_WINDUP and gap > speed * Balance.PULL_WINDUP + 1.5 and (ball or mana > 60.0): return "wind_pull"
	return ""

# ================================================================ как довести
func begin(p: int) -> void:
	_went = false
	_want = b._rng.randf_range(0.55, 1.0)
	if b._seen.shield: _want = maxf(0.4, Balance.DRILL_HEAVY_AT + 0.1)
	_for = b._rng.randf_range(1.1, 2.4)
	if p in [P.DRILL, P.METEOR] and mage.mana > price(p) + 26.0 and b._foe_dist() < 12.0 and b._rng.randf() < b._guard * 0.7: b._raise_shield(1.5)

func casting(p: int) -> bool: return mage.act == ACT[p] if ACT.has(p) else mage.casting != null and mage.casting.id == ID[p]

func run(p: int, it: Intent) -> void:
	var id: String = ID[p]
	var d := b._foe_dist()
	var los := b._seen.los
	var mine := casting(p)
	if mine: _went = true
	elif _went: _after(p); return
	elif b.plan_time > (1.6 if close(p) else 1.1) or mage.mana < mage.skill_cost(Kit.SKILLS[id][Kit.SKILL]): b._end_plan(0.15); return
	var clear := not (b._mindful and b._own_on_way(mage.global_position, b._last_pos, {P.WAVE: 1.7, P.DRILL: 0.4, P.PHOENIX: 0.8, P.STEP: 0.8, P.PULL: 0.6}.get(p, 0.25)))
	var straight := Combat.free_distance(mage, mage.chest(), mage.facing(), d) > d - 0.7
	match p:
		P.DRILL:
			var c := mage.charge
			var good := los and clear and straight and b._aim_ok(5.0)
			if not mine: it.drill = los and mage.act == Mage.Act.NONE
			elif c > 0.2 and (d < 2.6 or b._seen.act == Mage.Act.STAGGER) and good: it.drill = false
			else: it.drill = not (c >= _want and good) and b.plan_time < _want * Balance.DRILL_CHARGE + 1.2
			# так и не прицелился, а впереди свои: рывок сбрасывает заряд
			if mine and not it.drill and not clear and mage.dash_charges >= 1.0: it.drill = true; b._pending_dash = b._side_dash()
		P.HURRICANE:
			if not mine: it.hurricane = d < 3.6 or b.plan_time > 1.2 and d < 5.0
			else:
				# догнать некого или уже раскрутил и враг внутри: отпустить, пусть летит
				var spin := mage.casting.charging()
				var holds := mage.act_time < _for or spin > 0.5 and spin < 0.98 and d < 4.5
				it.hurricane = holds and mage.mana > 6.0 and not (mage.act_time > 0.5 and d > 6.5 and b._incoming() == 0)
				if b._mindful and mage.act_time > 0.4 and b._own_at(mage.global_position, Balance.HURRICANE_RADIUS_FULL * maxf(spin, 0.4)): it.hurricane = false
			if not mine: b._lunge(d, 3.0)
		_ when mine: pass                       # кнопку уже отпустил: иначе каст пошёл бы по второму кругу
		P.SWARM: it.fire_swarm = los and clear and b._aim_ok(25.0)
		P.METEOR: it.meteor = b._shown and b._aim_ok(40.0) and not (b._mindful and b._own_at(b._aim, Balance.METEOR_RADIUS * _size(p)))
		P.FIREWALL: it.fire_wall = b._shown and b._aim_ok(30.0)
		P.RIFT: it.rift = b._shown and b._aim_ok(15.0) and not (b._mindful and b._own_at(b._aim, 1.2))
		P.RING: it.fire_ring = d < 4.4 * _size(p) and not (b._mindful and b._own_at(mage.global_position, 4.0))
		P.SWEEP: if not b._lunge(d, Balance.SWEEP_RANGE - 0.8): it.sweep = d < Balance.SWEEP_RANGE - 0.4 and b._aim_ok(40.0) and not (b._mindful and b._own_near(Balance.SWEEP_RANGE, 70.0))
		P.FAN: if not b._lunge(d, 4.6): it.blade_fan = los and d < 5.4 and b._aim_ok(18.0) and not (b._mindful and b._own_near(d, 40.0))
		P.WAVE: it.wave = los and clear and straight and d < Balance.WAVE_RANGE - 0.4 and b._aim_ok(9.0)
		P.PULL: it.wind_pull = los and clear and straight and d < Balance.PULL_RANGE - 0.3 and b._aim_ok(14.0)
		P.PHOENIX: it.phoenix = los and clear and d < 6.6 and b._aim_ok(9.0) and _way_free(Balance.PHOENIX_FAR)
		P.STEP:
			if los and clear and d < 7.6 and _way_free(minf(Balance.WIND_STEP_FAR, d + 1.0)):
				var to := b._flat(b._last_pos - mage.global_position).normalized()
				it.move = Vector2(to.x, to.z)
				it.wind_step = true

## Впереди не камень, не пропасть и не огонь.
func _way_free(far: float) -> bool:
	var dir := b._flat(b._last_pos - mage.global_position).normalized()
	var at := mage.global_position + dir * far
	if Place.now.room(mage, dir, far) < far * 0.8 or b._beyond(at) > 0.3: return false
	return b.lvl.fire_care < 0.5 or not Combat.fire_across(mage, at, at, 0.6)

# ---------- связки
func _after(p: int) -> void:
	if follow(p): return
	b._end_plan(0.1 if p in [P.PULL, P.STEP, P.PHOENIX, P.RIFT] else -1.0)

## Начать то, что просится следом. Ученик почти никогда об этом не помнит.
func follow(p: int) -> bool:
	if b.lvl.kit.is_empty() and p not in ID or b._rng.randf() > b.lvl.combo + 0.35 * b.lvl.reads: return false
	var q := _next(p)
	if q == P.NONE: return false
	var v := b._vortex if p == P.VORTEX else null
	if q == P.GUST and v and (not is_instance_valid(v) or b._flat(v.global_position - mage.global_position).length() > Balance.GUST_RANGE - 0.5): return false
	b._begin(q as AIBrain.Plan)
	if p == P.VORTEX and q == P.BEAM and is_instance_valid(v): b._feed = v
	b._boost_until = maxf(b._boost_until, b._now + 0.5)
	return true

func _next(p: int) -> int:
	var d := b._foe_dist()
	if p in [P.PULL, P.STEP]: d = 2.0                       # после них враг уже рядом
	for q: int in FOLLOW.get(p, []):
		if _knows(q) and mage.mana - (price(p) if has(p) and b.plan != p else 0.0) >= b._price(q as AIBrain.Plan) * 0.9 and d < REACH.get(q, 13.0): return q
	return P.NONE

# ================================================================ где стоять и куда целить
func want_dist(p: int) -> float:
	return {P.SWARM: 8.0, P.FIREWALL: 7.0, P.METEOR: 9.0, P.RING: 2.4, P.PHOENIX: 5.0, P.DRILL: 9.5, P.SWEEP: 2.6, P.RIFT: 7.0, P.WAVE: 5.2, P.FAN: 3.4, P.STEP: 5.0, P.PULL: 4.6, P.HURRICANE: 1.6}[p]

func fly(p: int, d: float) -> float:
	match p:
		P.SWARM: return d / Balance.SWARM_SPEED * 0.4
		P.METEOR: return Balance.METEOR_FALL * 0.75 + maxf(0.0, Balance.METEOR_CAST - mage.act_time) * 0.6
		P.FIREWALL: return Balance.FIREWALL_DELAY * 0.7 + maxf(0.0, Balance.FIREWALL_CAST - mage.act_time)
		P.RIFT: return Balance.RIFT_DELAY + maxf(0.0, Balance.RIFT_CAST - mage.act_time)
		P.WAVE: return d / Balance.WAVE_SPEED + maxf(0.0, Balance.WAVE_WINDUP - mage.act_time)
		P.FAN: return d / Balance.BLADE_SPEED + Balance.BLADE_FAN_WINDUP * 0.7
		P.DRILL: return d / Balance.drill_speed(mage.charge) + 0.05
		P.PULL: return Balance.PULL_WINDUP
	return 0.0

func target(p: int, at: Vector3) -> Vector3:
	if p != P.METEOR and p != P.FIREWALL: return at
	# не на собственную голову
	var to := b._flat(at - mage.global_position)
	var least := Balance.METEOR_RADIUS * _size(p) + 0.8 if p == P.METEOR else 2.2
	return mage.global_position + to.normalized() * maxf(to.length(), least) if b.lvl.fire_care > 0.5 else at
