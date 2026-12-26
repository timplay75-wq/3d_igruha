class_name Balance
## Все числа боя в одном месте.
## Герой и маг-противник играют по одним и тем же числам: поменял здесь, поменялось у обоих. Отдельно только возврат рывка.
## const не меняются никогда. static var меняет меню правил во время игры (scripts/core/rules.gd), здесь их прежние значения.

# ---------- тело ----------
const HP := 100.0
const MANA := 100.0
const MANA_REGEN := 12.5          ## в секунду: полный запас за 8 секунд
static var SPEED := 5.4                ## метров в секунду
const ACCEL := 60.0
const BODY_RADIUS := 0.40
const CHEST := 1.15               ## высота, на которой летят снаряды

# ---------- рывок ----------
const DASH_CHARGES := 2
static var DASH_RECHARGE := 2.4        ## секунд на возврат одного заряда у героя
static var DASH_RECHARGE_FOE := 2.4    ## и у мага-противника
static var DASH_TIME := 0.20
static var DASH_DISTANCE := 4.0

# ---------- кулаки ----------
static var PUNCH_DAMAGE: Array[float] = [4.0, 4.0, 8.0]
const PUNCH_HIT_AT := 0.10        ## когда кулак долетает
const PUNCH_TIME := 0.27          ## длительность одного удара
const PUNCH_LAST_TIME := 0.46     ## третий удар длиннее
const PUNCH_CHAIN := 0.55         ## сколько ждём продолжения серии
const PUNCH_RANGE := 1.75
const PUNCH_ARC := 65.0           ## градусов в каждую сторону
const PUNCH_LUNGE := 5.5
const PUNCH_STAGGER := 0.20
const PUNCH_KNOCKBACK := 7.5      ## только третий удар

# ---------- зелья ----------
const POTIONS := 3
const POTION_HEAL := 45.0
const POTION_TIME := 1.15
const POTION_HEAL_AT := 0.80

# ---------- мана-снаряд ----------
const BOLT_COST := 9.0
const BOLT_DAMAGE := 9.0
static var BOLT_SPEED := 18.0
const BOLT_RADIUS := 0.20
const BOLT_WINDUP := 0.09
const BOLT_TIME := 0.40           ## темп стрельбы
const BOLT_LIFE := 1.5
static var BOLT_TURN := 0.0            ## градусов в секунду, на столько снаряд доворачивает к врагу
const BOLT_TURN_CONE := 28.0      ## видит врага только в этом угле перед собой, пролетел мимо и забыл
static var BOLT_SLOWS := false    ## три попадания подряд замедляют
const SLOW_WINDOW := 2.5          ## «подряд» значит не реже, чем раз в столько секунд
const SLOW_TIME := 1.6
const SLOW_MOVE := 0.55           ## во сколько раз медленнее идёт
const BOLT_MOVE := 0.80           ## множитель скорости ходьбы во время каста

# ---------- фаербол ----------
static var FIREBALL_CHARGE := 1.5      ## секунд до полного заряда
const FIREBALL_MIN := 0.30        ## быстрее этого не бросить
const FIREBALL_COST_START := 10.0
const FIREBALL_COST_FULL := 50.0  ## всего за полный заряд (вместе со стартом)
const FIREBALL_HOLD := 15.0       ## мана в секунду, пока держишь готовый
const FIREBALL_DAMAGE_MIN := 16.0
const FIREBALL_DAMAGE_MAX := 70.0
static var FIREBALL_SPEED_MIN := 14.0
static var FIREBALL_SPEED_MAX := 11.5
const FIREBALL_RADIUS_MIN := 0.22
const FIREBALL_RADIUS_MAX := 0.52
const FIREBALL_BLAST_MIN := 1.1
const FIREBALL_BLAST_MAX := 3.0
static var FIREBALL_NEAR := 0.0        ## пролетает от врага ближе этой доли радиуса взрыва и взрывается сам
static var FIREBALL_BACKFIRE := false ## сбитый заряд взрывается в руках у хозяина
const FIREBALL_BACKFIRE_DAMAGE := 0.5 ## доля урона, которую он получает
const FIREBALL_SPLASH := 0.60     ## доля урона в центре взрыва, если не прямое попадание
const FIREBALL_SPLASH_EDGE := 0.25
const FIREBALL_MOVE := 0.48
const FIREBALL_RECOVER := 0.26    ## после броска руки заняты

# ---------- огнемёт ----------
const FLAME_COST := 34.0          ## в секунду
const FLAME_START := 6.0
static var FLAME_DPS := 19.0
const FLAME_TICK := 0.10
static var FLAME_RANGE := 6.4
const FLAME_ANGLE := 15.0         ## градусов в каждую сторону
const FLAME_WINDUP := 0.16
const FLAME_MOVE := 0.50
const FLAME_TURN := 170.0         ## градусов в секунду, быстрее струю не развернуть

# ---------- столб огня ----------
static var PILLAR_COST := 28.0
static var PILLAR_CAST := 0.42
static var PILLAR_DELAY := 0.62        ## от метки на земле до взрыва
const PILLAR_RANGE := 13.0
static var PILLAR_RADIUS := 1.75
const PILLAR_DAMAGE := 28.0
static var PILLAR_BURN_TIME := 1.7     ## сколько потом горит земля
const PILLAR_BURN_DPS := 14.0
static var PILLAR_BREAKS_SHIELD := false ## бьёт из земли, и щит от него ломается
static var FIRE_STOPS_BOLTS := false   ## мана-снаряд не пролетает горящую землю насквозь, фаербол пролетает
const PILLAR_MOVE := 0.40
const PILLAR_RECOVER := 0.18

# ---------- горение ----------
const BURN_DPS := 2.0
const BURN_TIME := 2.5

# ---------- мана-щит ----------
const SHIELD_RAISE := 8.0         ## поставить
const SHIELD_DRAIN := 3.0         ## держать, в секунду
const SHIELD_PER_DAMAGE := 1.1    ## сколько маны снимает единица урона
const SHIELD_BREAK_AT := 38.0     ## удар сильнее этого ломает щит сразу
const SHIELD_BREAK_MANA := 25.0   ## и отнимает ещё столько маны
const SHIELD_LEAK := 0.55         ## доля урона, которая проходит при проломе
const SHIELD_BREAK_STAGGER := 0.45
const SHIELD_RADIUS := 1.05
const SHIELD_MOVE := 0.90

# ---------- удобство управления ----------
const INPUT_BUFFER := 0.18        ## нажал чуть раньше срока: действие не теряется

static func fireball_damage(c: float) -> float:
	return lerpf(FIREBALL_DAMAGE_MIN, FIREBALL_DAMAGE_MAX, pow(c, 1.35))
static func fireball_blast(c: float) -> float:
	return lerpf(FIREBALL_BLAST_MIN, FIREBALL_BLAST_MAX, c)
static func fireball_radius(c: float) -> float:
	return lerpf(FIREBALL_RADIUS_MIN, FIREBALL_RADIUS_MAX, c)
static func fireball_speed(c: float) -> float:
	return lerpf(FIREBALL_SPEED_MIN, FIREBALL_SPEED_MAX, c)
