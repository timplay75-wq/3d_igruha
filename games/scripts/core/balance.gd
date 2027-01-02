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
static var FOE_GAIT := true            ## маг ветра ходит быстрее и чаще рвётся вперёд, маг огня медленнее
static var MAGE_MEN := true            ## маги врага: новые модели, мужчины; иначе прежняя фигура в мантии
static var FOE_ICE_ALL := false        ## ледяной маг владеет всеми ледяными скиллами, а не четырьмя
static var FOE_KIT := 2              ## скиллы магов огня, ветра и двух стихий: 0 у каждой стихии одни и те же, 1 каждый бой другие, 2 другие, но после поражения те же
static var FOE_MATES := 0.5            ## какую долю урона получают от магов свои, когда магов в бою несколько
static var FOE_EDGE := 0.5             ## насколько остёр архимаг: 0 как в 0.3.0, 1 как в 0.2.0
static var DASH_TIME := 0.20
static var DASH_DISTANCE := 4.0
const MANA_DASH_COST := 10.0         ## мана-рывок: в нём урон не проходит
const MANA_DASH_AFTER := 0.06         ## и ещё столько секунд после него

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

# ---------- оружие героя ----------
static var GEAR := true           ## вещи героя помогают в бою; иначе только для вида
## damage: три удара серии. hit_at: когда удар долетает, time и last: сколько длятся первые два и третий. arc: градусов в каждую сторону.
## mana: сколько маны даёт каждый удар, если попал. Кулаки берут числа выше.
const WEAPONS := {
	dagger = {damage = [5.0, 5.0, 9.0], hit_at = 0.10, time = 0.27, last = 0.46, reach = 2.05, arc = 60.0},
	daggers = {damage = [4.0, 4.0, 13.0], hit_at = 0.10, time = 0.27, last = 0.46, reach = 2.05, arc = 60.0},
	sword = {damage = [8.0, 8.0, 13.0], hit_at = 0.15, time = 0.40, last = 0.56, reach = 2.3, arc = 70.0},
	falchion = {damage = [7.0, 7.0, 12.0], hit_at = 0.15, time = 0.40, last = 0.56, reach = 2.15, arc = 95.0},
	sword_golden = {damage = [9.0, 9.0, 15.0], hit_at = 0.15, time = 0.40, last = 0.56, reach = 2.3, arc = 70.0},
	greatsword = {damage = [14.0, 14.0, 22.0], hit_at = 0.26, time = 0.62, last = 0.80, reach = 2.7, arc = 80.0},
	spear = {damage = [8.0, 8.0, 12.0], hit_at = 0.15, time = 0.42, last = 0.58, reach = 3.1, arc = 22.0},
	staff = {damage = [6.0, 6.0, 10.0], hit_at = 0.15, time = 0.40, last = 0.56, reach = 2.3, arc = 65.0, mana = [5.0, 5.0, 9.0]},
	staff_orb = {damage = [5.0, 5.0, 9.0], hit_at = 0.15, time = 0.40, last = 0.56, reach = 2.3, arc = 65.0, mana = [3.0, 3.0, 5.0]},
	wand = {damage = [3.0, 3.0, 6.0], hit_at = 0.10, time = 0.27, last = 0.46, reach = 1.95, arc = 60.0},
}
const GEAR_REST := 4.0            ## лечащая вещь ждёт столько секунд после раны
const GEAR_BRUSH := 0.75          ## плащ задевает в рывке тех, кто ближе этого, не считая тел
const GEAR_BRUSH_FIRE := 6.0
const GEAR_BRUSH_COLD := 3.0
const GEAR_AMBUSH := 1.2          ## столько после рывка ждёт усиленный удар
const GEAR_FLEET := 1.2           ## и столько длится разбег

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

# ---------- сила: чужие снаряды в воздухе гасят друг друга, и слабый отнимает у сильного столько, сколько в нём было ----------
static var SHOTS_MEET := true     ## false: пролетают друг сквозь друга
const SHOTS_GAP := 0.15           ## сталкиваются, пройдя друг от друга ближе этого, не считая размеров
const SHOTS_EVEN := 0.03          ## почти равные пропадают оба
const BOLT_MIGHT := 0.2           ## пять мана-снарядов гасят полный фаербол
const BALL_MIGHT := 0.1           ## и сверху заряд
const ICICLE_MIGHT := 0.3
const CHIP_MIGHT := 0.12          ## осколки стены и оков
const SHACKLES_MIGHT := Vector2(0.3, 0.9)
const BLADE_MIGHT := 0.4
const WAVE_MIGHT := 0.9
const DRILL_MIGHT := Vector2(0.3, 1.2)
const FLAME_MIGHT := 0.7          ## струя огнемёта против того, что в неё влетело
const FLAME_REGAINS := 0.8        ## сбитая струя за секунду отрастает на столько
const FIREWALL_MIGHT := 0.65      ## огонь против ледяных снарядов: сосулька 0,3, полные оковы 0,9
const METEOR_MIGHT := 0.55
const PILLAR_MIGHT := 0.45
const FIRERING_MIGHT := 0.5
const FROST_WEARS := 0.4          ## осколки из-под земли отнимают столько силы у фаербола над ними
const SAME_WEAR := 0.12           ## горящий ветер и чужой огонь пролетают насквозь и теряют по столько
const BALLS_BOOM := 1.4           ## два фаербола взорвались вместе: во столько раз шире
const WIND_BRUSH := 0.3           ## разрез сдувает такую долю своей силы с того, над чем пролетел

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

# ---------- разрез ----------
const BLADE_COST := 12.0           ## дороже мана-снаряда и вдвое реже его, зато широкий, мгновенный и насквозь
const BLADE_DAMAGE := 11.0
static var BLADE_SPEED := 46.0
static var BLADE_RANGE := 7.0     ## дальше рассеивается
const BLADE_BIRTH := 0.5          ## половина ширины у руки
const BLADE_WIDTH := 1.5          ## и когда дуга раскрылась
const BLADE_OPEN := 2.5           ## раскрывается на стольких метрах
const BLADE_WINDUP := 0.16
const BLADE_TIME := 0.80          ## темп
const BLADE_LIT := 1.5            ## пролетело сквозь огонь: урон во столько раз больше, и поджигает

# ---------- сильные разрезы: дорогие, снаряд о них гаснет, а они только слабеют ----------
const CUT_WEAKENS := 0.3          ## столько силы отнимает каждый погашенный снаряд
const CUT_LEAST := 0.4            ## слабее этого уже не станет
static var CUTS_BREAK := true     ## взмах и рассечение ломают щит

static var SWEEP_COST := 28.0     ## взмах: широкая дуга перед собой режет всё сразу, ничего не летит
static var SWEEP_DAMAGE := 24.0
const SWEEP_RANGE := 4.5
const SWEEP_ANGLE := 80.0         ## градусов в каждую сторону
static var SWEEP_WINDUP := 0.24   ## при замахе короче 0,3 архимаг не успевает отскочить, и взмах бьёт наверняка: поэтому и урон меньше прежних 30
static var SWEEP_TIME := 0.60
static var SWEEP_STEADY := 12.0   ## удар слабее этого взмах не сбивает; 0 = сбивает любой
const SWEEP_STUN := 0.2           ## если только не оглушает дольше этого
const SWEEP_PUSH := 7.0
const SWEEP_MOVE := 0.60

static var RIFT_COST := 22.0      ## рассечение: под прицелом вспыхивает линия и через миг режет всё, что на ней
static var RIFT_DAMAGE := 30.0
const RIFT_REACH := 9.5           ## дальше этого от себя не поставить
const RIFT_LONG := 6.0
static var RIFT_THICK := 0.40     ## половина толщины
static var RIFT_CAST := 0.15
static var RIFT_DELAY := 0.22
const RIFT_RECOVER := 0.30
static var RIFT_LOOK := 0         ## вид: 0 росчерк ветра, 1 разрыв в воздухе, 2 щель в земле

static var WAVE_COST := 32.0      ## волна: серп в четыре метра проносится насквозь. Уйти от неё труднее всего, поэтому и дороже
static var WAVE_DAMAGE := 30.0
const WAVE_SPEED := 27.0
static var WAVE_RANGE := 8.0
const WAVE_BIRTH := 0.8
const WAVE_WIDTH := 2.0
const WAVE_OPEN := 2.5
static var WAVE_WINDUP := 0.28
static var WAVE_RECOVER := 0.28
static var WAVE_ROUND := true     ## колонна прорезает в волне дыру, а не гасит её целиком
const WAVE_MOVE := 0.50

# ---------- сверло: долго закручивается, летит почти мгновенно, прошивает всё, кроме камня ----------
static var DRILL_CHARGE := 1.7    ## секунд до полной раскрутки
const DRILL_COST_START := 8.0
const DRILL_COST_FULL := 36.0
const DRILL_DAMAGE_MIN := 12.0
static var DRILL_DAMAGE := 50.0
const DRILL_SPEED_MIN := 36.0
static var DRILL_SPEED := 75.0    ## через всю арену за треть секунды
const DRILL_RADIUS := 0.28
const DRILL_RANGE := 27.0
static var DRILL_HEAVY_AT := 0.25 ## с такой раскрутки ломает щит
const DRILL_PUSH := 10.0
const DRILL_RECOIL := 6.0         ## отдача
const DRILL_MOVE := 0.38

# ---------- порыв ветра ----------
const GUST_COST := 15.0
const GUST_DAMAGE := 5.0
const GUST_WINDUP := 0.12
const GUST_TIME := 0.42
const GUST_RANGE := 5.0
const GUST_ANGLE := 40.0          ## градусов в каждую сторону
static var GUST_PUSH := 38.0      ## толчок, м/с: вплотную отбрасывает на пять с лишним метров, издалека на три
static var GUST_RECOIL := 8.5     ## и самого мага назад: чуть больше метра, вдвое меньше рывка
const GUST_STAGGER := 0.22
static var GUST_TURNS := true     ## снаряды и фаерболы летят обратно, уже как свои
const GUST_BALL_SPEED := 1.3      ## и быстрее, чем прилетели
const GUST_LASTS := 0.18          ## столько после толчка он ещё ловит то, что летит навстречу
const GUST_FEEDS_VORTEX := 1.5    ## секунд жизни вихрю, который он толкнул

# ---------- вихрь ----------
const VORTEX_COST := 24.0
const VORTEX_CAST := 0.40
const VORTEX_RECOVER := 0.15
const VORTEX_RADIUS := 1.35
const VORTEX_RADIUS_HOT := 1.95   ## раздутый огнём
static var VORTEX_SPEED := 3.2
static var VORTEX_LIFE := 6.0
const VORTEX_DPS := 9.0
const VORTEX_DPS_HOT := 26.0      ## полностью огненный
static var VORTEX_PULL := 14.0    ## м/с за секунду, тянет к середине: идущего замедляет, стоящего несёт до 2 м/с
static var VORTEX_TURN := 45.0    ## градусов в секунду, на столько поворачивает к ближайшему врагу хозяина
static var VORTEX_REACH := 4.5    ## с скольких метров начинает тянуть, на краю вдвое слабее
static var VORTEX_BEND := 2.2     ## тянет и всё, что летит рядом: загибает путь по дуге такого радиуса, метров; 0 = не трогает
const VORTEX_CATCH := 3.5         ## с скольких метров
static var VORTEX_MERGE := true   ## встретились два: сливаются в один
const VORTEX_DRAWN := 1.6         ## соседние вихри притягиваются, каждый идёт к другому, м/с
const VORTEX_MOST := 3.0          ## больше трёх в одном не растёт
const VORTEX_MERGE_LIFE := 0.3    ## столько от жизни слабого достаётся сильному
const VORTEX_SPIN_UP := 0.8       ## раскручивается столько секунд, поэтому хозяина за собой не тащит
static var VORTEX_EATS_BOLTS := true
static var BOLT_EATS_VORTEX := 1.0 ## и каждый укорачивает ему жизнь на столько секунд

# ---------- удар о камень ----------
static var SLAM_AT := 6.0         ## отбросило в стену или колонну быстрее, чем столько м/с: больно; больше 100 = никогда
const SLAM_PUSH := 8.0            ## толчок слабее этого не швыряет: кулаком о стену не ударить
const SLAM_DAMAGE := 8.0
const SLAM_PER_SPEED := 0.8       ## и столько за каждый м/с сверх этого
const SLAM_STUN := 0.35
const SLAM_STUN_PER_SPEED := 0.03
static var BRACE_TIME := 3.0      ## ударило о камень: столько он упирается, порыв его почти не двигает и не сбивает. 0 = можно бить о камень подряд
const BRACE_LETS := 0.2           ## такая доля толчка до него всё же доходит

# ---------- ветер и огонь ----------
static var WIND_FEEDS_FIRE := true ## огонь поджигает ветер, ветер раздувает огонь
const VORTEX_HEAT := 0.85         ## за секунду огнемёта; 1 = полностью огненный
const VORTEX_HEAT_GROUND := 0.55  ## за секунду над горящей землёй
const VORTEX_HUNGER := 2.2        ## огонь съедает вихрь: полностью огненный живёт в 1 + столько раз меньше
static var VORTEX_BOOM_AT := 0.4  ## с такого заряда фаербол взрывает вихрь, а слабее только поджигает; больше 1 = не взрывает никогда
static var VORTEX_BOOM_SIZE := 2.0 ## во сколько раз шире обычного полного взрыва
const VORTEX_BOOM_DAMAGE := 80.0  ## в самой середине, к краю меньше; щит ломает
const VORTEX_BOOM_EDGE := 0.35
const VORTEX_FUSE := 0.35          ## перед взрывом втягивает всё вокруг: видно, что сейчас рванёт
const VORTEX_FUSE_PULL := 30.0
static var WIND_CLASH := true     ## ветер не пролетает сквозь чужое: с огнём взрывается, снаряд гасит
const CLASH_SIZE := 1.5           ## во сколько раз шире взрыв фаербола, встретившего лезвие
static var WIND_BALL := 0         ## ветер и фаербол: 0 решает сила, 1 всегда взрыв, 2 огонь всегда растёт, 3 ветер всегда его съедает
static var WIND_EVEN := Vector2(0.6, 1.6) ## сила ветра к силе шара. Меньше первого: шар растёт, больше второго: гаснет, между ними взрыв
static var WIND_OWN := 0          ## и свой фаербол: 0 так же, 1 всегда взрыв, 2 не замечает
static var FAN_BALL := 0          ## раздутый чужой: 0 растёт, 1 глотает ветер и не растёт, 2 растёт, но уходит вбок
static var DRILL_THROUGH := true  ## сверло прошивает фаербол и летит дальше горящим
const DRILL_LEAST := 0.25         ## если оно хотя бы вот настолько его сильнее
const FAN_GROWS := 0.6            ## такая доля силы ветра достаётся шару. Полному расти некуда, у него ширится взрыв
const SLASH_MIGHT := 0.9          ## сила взмаха и рассечения против фаербола
const FAN_DAMAGE := 6.0           ## лезвие или порыв по горящему: огонь вспыхивает заново
const FAN_WAVE := 14.0            ## порыв над горящей землёй гонит волну огня
const FAN_WAVE_LENGTH := 3.5      ## на столько дальше края огня
const FAN_EATS := 2.0             ## и земля догорает на столько секунд раньше
static var GROUND_FAN := 0        ## порыв по горящей земле: 0 ползёт по ветру и бьёт волной, 1 только волна, земля догорит раньше, 2 только ползёт, 3 тухнет
static var EMBERS := 1.0          ## если гореть осталось меньше, ветер её тушит

# ---------- пар и взрывная волна ----------
static var STEAM := 2.5           ## сколько висит пар, где огонь встретил лёд; 0 = только картинка
const STEAM_LEAST := 0.15         ## от встречи слабее этой облака не будет
const STEAM_SIZE := Vector2(1.0, 2.0) ## радиус от слабой и от сильной встречи, м
const STEAM_MOST := 2.4
const STEAM_CLOUDS := 6
const STEAM_BLINDS := 11.0        ## на столько градусов сильнее ошибается маг, целясь сквозь него
static var FIRE_ON_ICE := true    ## горящая земля на льду догорает быстрее
static var SHOCK := 0             ## сильный взрыв: 0 сносит слабые снаряды, мелкий огонь, пар и толкает вихри, 1 только снаряды, 2 никого
const SHOCK_AT := 0.5             ## с такого урона, 1 это полный фаербол
const SHOCK_MIGHT := 0.45         ## снаряды не сильнее этого, если взрыв полный
const SHOCK_BURNT := 2.0          ## огонь, которому гореть меньше

# ---------- холод: копится в бойце, замедляет, а накопившись целиком, замораживает ----------
const CHILL_MOVE := 0.50          ## во столько раз медленнее идёт, когда холод почти полный
const CHILL_STAYS := 1.0          ## столько секунд без нового холода он держится
const CHILL_FADES := 0.35         ## потом уходит, доля в секунду
static var FREEZE_TIME := 1.2     ## накопился целиком: столько стоит замёрзшим
static var FREEZE_AGAIN := 4.0    ## и столько потом его не заморозить снова
const CRACK_AT := 18.0            ## удар по замёрзшему не слабее этого (или кулак) разбивает лёд
static var CRACK_DAMAGE := 1.4    ## и бьёт во столько раз больнее
const SHIELD_COLD := 0.35         ## такая доля холода проходит сквозь мана-щит, а оковы не проходят совсем

# ---------- лёд, ветер и огонь ----------
static var WIND_TAKES_ICE := true ## ветер подхватывает холод: разрез и вихрь становятся ледяными
const ICED_CHILL := 1.0           ## сколько холода несёт ледяной разрез
const VORTEX_CHILL := 0.16        ## полностью ледяной вихрь, четыре раза в секунду
const ICE_EATS_VORTEX := 1.2      ## холод силой 1 отнимает у вихря столько секунд
const ICE_EATS_FIRE := 3.0        ## и у горящей земли

# ---------- огненный и ледяной режимы ----------
static var MODE_STRONG := 1.3     ## своя стихия бьёт во столько раз сильнее
static var MODE_WEAK := 0.55      ## чужая слабее
static var MODE_WIDE := 1.2       ## своя шире
# ледяной ветер, когда включены и ледяной режим, и холод вокруг
static var DEEP_GALE := true
const DEEP_GALE_BITE := 1.25      ## урон разреза, волны и сверла
const DEEP_GALE_WIDE := 1.3       ## разрез и волна шире
const DEEP_GALE_CHILL := 1.5
const DEEP_GALE_SPEED := 0.88     ## тяжелее, поэтому летит медленнее
const DEEP_DRILL_SPEED := 0.70    ## а сверло, полное осколков, заметно медленнее
# разгон: чистый ветер попадает подряд и с каждым разом быстрее. Промах сбивает
static var RUSH := true
const RUSH_MOST := 5
const RUSH_CAST := 0.06           ## за каждое попадание быстрее каст
const RUSH_RUN := 0.04            ## и бег
const RUSH_LASTS := 4.0           ## столько без попаданий, и разгон пропал
const RUSH_WAIT := 1.4            ## за столько каст должен попасть, иначе промах. Вихрю, сверлу и урагану втрое дольше
static var MODE_BLAST := 1.35      ## огненные взрывы в огненном режиме шире
static var MODE_NARROW := 0.7     ## чужая меньше
static var MODE_SHORT := 0.55     ## и держится меньше
static var MODE_FAST := 1.25      ## своя колдуется во столько раз быстрее
static var MODE_SLOW := 0.7       ## чужая медленнее
static var MODE_CHEAP := 0.8      ## и столько стоит от обычной цены своя
static var MODE_DEAR := 1.2       ## и чужая
# холод вокруг помогает льду и мешает огню, но слабее режима. Вместе они перемножаются
static var AURA_STRONG := 1.2
static var AURA_WEAK := 0.75
static var AURA_WIDE := 1.12
static var AURA_NARROW := 0.85
static var AURA_SHORT := 0.8
static var AURA_FAST := 1.12
static var AURA_SLOW := 0.85
static var AURA_CHEAP := 0.9
static var AURA_DEAR := 1.15
# двойной лёд: режим и холод вокруг вместе. Не сумма и не произведение (1,56 и 1,34), а своя прибавка, больше
static var DEEP_OWN := true
const DEEP_STRONG := 1.9
const DEEP_WIDE := 1.7
const DEEP_LASTS := 1.5           ## лёд лежит дольше, и замёрзшие стоят дольше
const DEEP_AGAIN := 0.5           ## и заморозить снова можно вдвое скорее
# сколько холода берёт самого мага, пока включено одно из двух и пока оба: от своего льда и от чужого
static var ICE_SPARES := true
const ICE_LETS := Vector2(0.35, 0.7)
const DEEP_LETS := Vector2(0.0, 0.4)
const CHILL_SAFE := 0.75          ## выше этого холод не поднимется, если заморозить сейчас нельзя
static var MODE_BOLTS := true     ## мана-снаряды в режиме его цвета, чуть больнее и с маленьким эффектом
const BOLT_TINT_DAMAGE := 1.5
const BOLT_TINT_BURN := 1.2       ## столько секунд горит
const BOLT_TINT_CHILL := 0.10
const MODE_VORTEX := 0.45         ## вихрь сразу настолько горячий или ледяной

# ========== лёд, снаряды: сосулька, луч, оковы, град, раскол ==========
const ICICLE_COST := 12.0
const ICICLE_DAMAGE := 9.0
const ICICLE_CHILL := 0.30         ## четыре подряд замораживают
const ICICLE_SPEED := 26.0
const ICICLE_RADIUS := 0.18
const ICICLE_RANGE := 20.0
const ICICLE_WINDUP := 0.14
const ICICLE_DEEP := 1.4           ## двойной лёд: крупнее, сильнее и ломает щит
const ICICLE_TIME := 0.55          ## темп: держишь клавишу, и летят одна за другой
const ICE_BEAM_START := 5.0
const ICE_BEAM_COST := 26.0        ## маны в секунду
const ICE_BEAM_WINDUP := 0.20
const ICE_BEAM_RANGE := 9.0
const ICE_BEAM_WIDE := 0.15        ## от середины до края, м
const ICE_BEAM_DEEP := 1.5         ## двойной лёд: во столько раз ещё толще
const ICE_BEAM_DPS := 9.0
static var ICE_BEAM_CHILL := 0.55  ## холода в секунду: две секунды подряд, и замёрз
const ICE_BEAM_TICK := 0.10
const ICE_BEAM_COOLS := 1.0        ## столько холода в секунду огню на земле, вихрю и ледяной стене
const ICE_BEAM_TURN := 110.0       ## градусов в секунду: за тем, кто бежит вокруг, не успеть
const ICE_BEAM_MOVE := 0.50
const SHACKLES_COST_START := 12.0
const SHACKLES_COST_FULL := 40.0   ## всего за полный заряд, вместе со стартом
const SHACKLES_CHARGE := 1.2       ## секунд до полного
const SHACKLES_MIN := 0.25         ## быстрее этого не бросить
const SHACKLES_MOVE := 0.50
const SHACKLES_RANGE := 18.0
# дальше пары: без заряда и с полным
const SHACKLES_SPEED := Vector2(17.0, 20.0)
const SHACKLES_RADIUS := Vector2(0.30, 0.45)
const SHACKLES_DAMAGE := Vector2(6.0, 14.0)
const SHACKLES_CHILL := Vector2(0.25, 0.60)
static var SHACKLES_BIND := Vector2(0.8, 2.4)   ## столько секунд ноги примёрзли: колдовать можно, идти и рваться нельзя
static var SHACKLES_HEAVY_AT := 0.25   ## с такого заряда ломают щит
const SHACKLES_SHARDS := 7         ## полные разбились о камень: столько осколков
const SHACKLES_FAN := 65.0         ## градусов в каждую сторону
const SHACKLES_SHARD_DAMAGE := 6.0
const SHACKLES_SHARD_CHILL := 0.2
const SHACKLES_SHARD_FAR := 6.0
const HAIL_COST := 32.0
const HAIL_CAST := 0.45
const HAIL_RECOVER := 0.16
const HAIL_MOVE := 0.40
const HAIL_REACH := 11.0
const HAIL_RADIUS := 2.6           ## дальше этого от середины глыба не достанет
const HAIL_DELAY := 0.6            ## метка видна столько до первой глыбы
const HAIL_LASTS := 3.0            ## и столько сыплется
const HAIL_EVERY := 0.15           ## столько между глыбами. Круг шире, глыбы чаще: густота одна
const HAIL_SHADOW := 0.35          ## тень глыбы видна столько до удара
const HAIL_BITE := 0.7             ## во столько метров вокруг бьёт одна глыба
const HAIL_DAMAGE := 5.0
const HAIL_CHILL := 0.22
const HAIL_COOLS := 0.12           ## столько холода каждая глыба даёт огню на земле и вихрю
const HAIL_DRIFT := 2.2            ## порыв ветра сносит град на столько метров
const SHATTER_COST := 22.0
const SHATTER_WINDUP := 0.25
const SHATTER_RECOVER := 0.24
const SHATTER_MOVE := 0.25
const SHATTER_REACH := 7.5
const SHATTER_SPEED := 24.0        ## так быстро волна бежит по земле, м/с
const SHATTER_FROZEN := 26.0       ## по замёрзшему; лёд на нём треснет и сам умножит удар
const SHATTER_COLD := Vector2(6.0, 16.0)   ## по озябшему: столько всегда и ещё столько за полный холод
const SHATTER_BOUND := 8.0         ## и столько сверху, если ноги примёрзли
const SHATTER_PLAIN := 5.0         ## остальным
const SHATTER_NEAR := 3.0          ## и только ближе этого
static var SHATTER_EATS := true    ## весь холод на враге уходит в удар: второй раз по нему бить уже нечем
const SHATTER_SPIKES := 8          ## на столько сосулек разлетается ледяной вихрь
const SHATTER_NEXT := 0.6          ## каждый следующий взрыв того же раскола бьёт бойца во столько раз слабее
const SHATTER_EDGE := 0.5          ## и у края взрыва такая доля
const SHATTER_DEEP := 1.3          ## двойной лёд: взрывы шире во столько раз
const SHATTER_BODY := 12.0         ## лёд на враге взорвался: столько тем, кто рядом с ним
const SHATTER_BODY_FAR := 1.8
static var ICE_TRACES := true      ## ледяные снаряды оставляют следы
const TRACES := 14                 ## столько у одного мага, дальше старый пропадает
const TRACE_LIFE := 7.0
const TRACE_MOST := 1.2            ## больше этого, срастаясь, не вырастет, м
const TRACE_HOLDS := 0.3           ## тот, что держит за ноги: до такого холода
const TRACE_MELTS := 9.0           ## жар силой 1 отнимает столько секунд
const TRACE_REACH := 0.7           ## взрыв шире самого следа на столько
const TRACE_BLAST := Vector2(4.0, 10.0)   ## урон: столько всегда и ещё столько за метр
const TRACE_CHILL := 0.12
const CHIP_TRACE := 0.28           ## какие следы оставляют: осколки, сосулька, градина, луч, оковы слабые и полные, клыки
const ICICLE_TRACE := 0.45
const HAIL_TRACE := 0.40
const BEAM_TRACE := 0.38
const SHACKLES_TRACE := Vector2(0.5, 0.95)
const SPIKES_TRACE := 0.9
const SPIKES_BLAST := 14.0         ## раскол по ледяным клыкам
const HAIL_BLAST := 14.0           ## и по граду, пока он сыплется
const WALL_BLAST := 20.0           ## и по стене: вплотную, ломает щит
const WALL_BLAST_FAR := 1.6
const WALL_SKIRT := 0.8            ## двойной лёд: слабая наледь вокруг стены, пятна такого радиуса

# ========== лёд, земля: стена, мороз, холод вокруг ==========
const WALL_COST := 28.0
const WALL_CAST := 0.35
const WALL_RECOVER := 0.20
const WALL_MOVE := 0.45
const WALL_REACH := 8.0           ## дальше этого от себя не поставить
const WALL_NEAR := 1.3            ## и ближе тоже: в себя она не растёт
const WALL_LONG := 4.5
const WALL_HIGH := 2.2
const WALL_THICK := 0.5
const WALL_GROW := 0.25           ## вырастает волной от середины к краям
static var WALL_LIFE := 9.0
const WALL_HP := 60.0
const WALL_MOST := 2              ## столько стен у одного мага, дальше старая осыпается
const WALL_FIRE := 2.2            ## огонь бьёт её во столько раз больнее: полный фаербол сносит сразу
const WALL_LIT := 0.85            ## горящий разрез и сверло: полное сверло снимает две трети прочности
const GALE_LIT := 1.8             ## и во столько раз больнее бьёт её горящий удар ветром
const WALL_WIND := 0.55           ## ветер слабее, а вихрь её не берёт совсем
const WALL_FLAME := 40.0          ## столько прочности в секунду снимает огнемёт
const WALL_HEALS := 14.0          ## холод силой 1 чинит на столько
const WALL_PUSH := 7.0            ## м/с: кто стоял на её месте, того выталкивает наружу
const WALL_SHARDS := 11           ## раскол: столько осколков летит веером от того, кто расколол
const WALL_SHARD_DAMAGE := 7.0
const WALL_SHARD_CHILL := 0.2
const WALL_SHARD_SPEED := 19.0
const WALL_SHARD_FAR := 8.0
const WALL_FAN := 26.0            ## градусов в каждую сторону
const KNIGHT_HACKS := 20.0        ## столько прочности в секунду рыцарь рассчитывает снять мечом: дольше обходить, рубит

const FROST_COST := 22.0
const FROST_CAST := 0.30
const FROST_RECOVER := 0.18
const FROST_MOVE := 0.4
const FROST_LONG := 8.0
const FROST_FROM := 0.6           ## начинается чуть впереди ног: сам маг на своей наледи не стоит, пока не зайдёт
const FROST_NARROW := 1.4         ## ширина у ног
const FROST_WIDE := 2.6           ## и в конце полного пути
const FROST_SPEED := 14.0
const FROST_DAMAGE := 12.0        ## кого накрыло фронтом
const FROST_CHILL := 0.35
static var FROST_LIFE := 5.0      ## столько лежит
const FROST_HOLDS := 0.6          ## пока стоишь на ней, холод подтягивается до этого и не уходит
const FROST_GRIP := 1.6           ## так быстро, за секунду
const FROST_MELTS := 5.0          ## жар силой 1 (полный фаербол) отнимает столько секунд
const FROST_GUST_DAMAGE := 6.0    ## порыв сдувает с неё ледяную крошку
const FROST_GUST_CHILL := 0.3
const FROST_GUST_FAR := 3.0       ## и несёт её на столько дальше края
const FROST_GUST_EATS := 1.0      ## а сама наледь от этого тоньше: на столько секунд меньше
const FROST_SPIKES := 14.0        ## раскол: шипы разом бьют всех, кто на ней

const CHILL_COST := 8.0
static var CHILL_DRAIN := 13.0    ## маны в секунду: вровень с возвратом, поэтому она почти не копится
const CHILL_RADIUS := 3.2
const CHILL_TICK := 0.25          ## так часто студит
const CHILL_RATE := 0.35          ## холода в секунду: рядом с ним замерзают примерно за три
const CHILL_DPS := 3.0
const CHILL_DOUSES := 2.5         ## с такой силой он за секунду остужает горящую землю, которую задел
const CHILL_EATS_BALL := 0.35     ## и столько заряда влетевший чужой фаербол
const CHILL_FEARS := 1.2          ## жар силой 1 прогоняет столько холода из круга
const CHILL_RECOVERS := 0.5       ## а возвращается он с такой скоростью, долей в секунду

# ========== огонь: стена, метеор, кольцо, феникс ==========
const FIREWALL_COST := 30.0       ## стена огня: полоса поперёк прицела сначала лежит меткой, потом горит стеной
const FIREWALL_CAST := 0.40
const FIREWALL_RECOVER := 0.18
const FIREWALL_MOVE := 0.40
const FIREWALL_REACH := 9.0       ## дальше этого от себя не поставить
const FIREWALL_LONG := 6.0
const FIREWALL_HALF := 0.55       ## половина толщины
const FIREWALL_DELAY := 0.60      ## от метки до огня
const FIREWALL_SPREAD := 0.20     ## и за столько он добегает от середины до краёв
const FIREWALL_DAMAGE := 10.0     ## кого застал, когда вспыхнул
static var FIREWALL_BURN := 4.5   ## сколько потом горит
const FIREWALL_DPS := 12.0
static var FIREWALL_EATS := true  ## мана-снаряды и сосульки в ней сгорают, фаерболы пролетают
const FAN_SPEED := 15.0           ## волна, которую порыв погнал с горящей полосы, м/с

const METEOR_COST := 45.0         ## метеор: долго и дорого, зато от него не закрыться, только уйти с метки
const METEOR_CAST := 0.90         ## пока руки подняты, его ещё можно сбить
const METEOR_RECOVER := 0.20
const METEOR_MOVE := 0.35
const METEOR_REACH := 13.0
static var METEOR_FALL := 0.85    ## от метки до удара: с середины уйдёшь только рывком, с края и шагом
const METEOR_RADIUS := 3.2
const METEOR_DAMAGE := 60.0       ## в самой середине; щит ломает
const METEOR_EDGE := 0.45         ## и такая доля у края
const METEOR_PUSH := 12.0
const METEOR_STUN := 0.50
const METEOR_MELTS := 4.0         ## жар для ледяного: во столько раз сильнее полного фаербола, сносит и на краю
const METEOR_BURN := 4.5          ## потом столько горит земля, как стена огня
const METEOR_BURN_RADIUS := 1.6
const METEOR_DPS := 14.0
const FIRERING_COST := 30.0       ## огненное кольцо: ответ тем, кто обступил
const FIRERING_CAST := 0.40       ## присел и набирает огонь: стоит на месте, и его можно сбить
const FIRERING_RECOVER := 0.22
const FIRERING_RADIUS := 5.5
const FIRERING_SPEED := 13.0      ## с такой скоростью бежит вал
const FIRERING_DAMAGE := 18.0     ## вплотную
const FIRERING_EDGE := 12.0       ## у самого края
const FIRERING_PUSH := 8.5        ## прижатого к камню ударит о камень
const FIRERING_STUN := 0.25
const FIRERING_HEAT := 1.0        ## жар для вихрей и льда: как полный фаербол
static var FIRERING_BREAKS := true ## ломает ли щит
static var FIRERING_EATS := true  ## мана-снаряды и лёд сгорают в валу
const PHOENIX_COST := 32.0        ## жар феникса: пронестись сквозь врагов
const PHOENIX_CAST := 0.18        ## крылья раскрываются, в этот миг его ещё можно сбить
const PHOENIX_TIME := 0.32        ## столько летит
const PHOENIX_FAR := 7.0          ## и столько метров
const PHOENIX_RECOVER := 0.16
const PHOENIX_DAMAGE := 20.0
const PHOENIX_REACH := 0.55       ## на столько метров вбок достаёт крыльями
const PHOENIX_PUSH := 5.0
const PHOENIX_STUN := 0.25
static var PHOENIX_BREAKS := true ## ломает ли щит
const PHOENIX_HEAT := 0.6         ## жар для вихрей и льда на пути
const PHOENIX_TRAIL := 2.5        ## столько горит след
const PHOENIX_HALF := 0.45        ## половина его ширины
const PHOENIX_BEHIND := 0.85      ## след кончается за спиной, сам он в нём не стоит
const PHOENIX_DPS := 10.0
static var PHOENIX_DASH := false  ## тратит ли заряд рывка

# ========== ветер: ураган, веер, шаг ==========
static var WIND_TEMPER := true    ## порыв, взмах и рассечение берут стихию из режима, а лёд на пути их леденит. Горят взмах и рассечение как разрез, BLADE_LIT
const GUST_FIRE := 4.0            ## огненный порыв: на столько больнее, и поджигает
const GUST_GIVES := 0.35          ## и столько жара или холода отдаёт тому, что лежит на пути. 1: полный фаербол
const GUST_CHILL := 0.35          ## ледяные порыв, взмах и рассечение: сколько холода несут
const SWEEP_CHILL := 0.50
const RIFT_CHILL := 0.60

const HURRICANE_COST := 8.0      ## ураган: старт, а дальше за каждую секунду, пока держишь
const HURRICANE_DRAIN := 19.0
const HURRICANE_RADIUS := 2.0     ## сразу и когда раскрутился, метров
const HURRICANE_RADIUS_FULL := 4.5
const HURRICANE_GROW := 1.5       ## раскручивается столько секунд
const HURRICANE_LEAST := 0.30     ## короче не бывает
const HURRICANE_RECOVER := 0.22
const HURRICANE_MOVE := 0.45
static var HURRICANE_DPS := 8.0   ## четыре раза в секунду понемногу, каст этим не сбить
const HURRICANE_BREAK := 12.0     ## сам он сбивается только таким ударом и сильнее
const HURRICANE_DRAG := 6.0       ## несёт по кругу и затягивает, м/с. Идущий выйдет наружу, но не сразу
const HURRICANE_PULL := 2.0
static var HURRICANE_THROW := 22.0 ## отпустил полностью раскрученный: так швыряет наружу, м/с. О камень больно
const HURRICANE_SLAP := 4.0       ## и столько урона сам бросок
const HURRICANE_STUN := 0.25
static var HURRICANE_HEAVY_AT := 0.5 ## огненный, раскрученный хотя бы настолько, броском ломает щит
const HURRICANE_CHILL := 0.35     ## ледяной: холода в секунду. Огненный бьёт как горящий разрез, BLADE_LIT
const HURRICANE_KEEPS := 0.55      ## режим сам подливает столько огня или льда в секунду: чужой луч гасит его за полторы
const HURRICANE_DRIFTS := 0.7      ## сносит лёд на земле, м/с
# ветер против ледяной стены: сколько прочности из 60 снимает. Горящий в GALE_LIT раз больше
const GALE_SWEEP := 13.0
const GALE_RIFT := 15.0
const GALE_STEP := 8.0
const GALE_STORM := 7.0            ## ураган, в секунду
const GALE_BURST := 22.0           ## и его бросок
static var RIFT_STOPS := true      ## рассечение обрывает чужой луч, дыхание и огнемёт
const GUST_CHOKES := 1.0           ## порыв сбивает струю огнемёта
const GUST_BACKFIRE := 6.0         ## и столько обжигает самого мага
const HURRICANE_TAKES := 2.0      ## набирает жар или холод от того, что внутри, за секунду
const HURRICANE_COOLS := 0.25     ## и теряет, когда ушёл
static var HURRICANE_EATS := true ## гасит снаряды, а фаербол закручивает и бросает во врага
const HURRICANE_TURNS := 14.0     ## как быстро заворачивает фаербол, рад/с

const BLADE_FAN_COST := 25.0      ## веер: пять обычных разрезов разом
const BLADE_FAN_WINDUP := 0.30
const BLADE_FAN_RECOVER := 0.30
const BLADE_FAN_COUNT := 5
const BLADE_FAN_ANGLE := 72.0     ## от крайнего до крайнего, градусов
const BLADE_FAN_RANGE := 6.0
const BLADE_FAN_DUE: Array[float] = [1.0, 0.5, 0.0]   ## сколько одна цель получает от первого, второго и всех остальных

const WIND_STEP_COST := 16.0      ## шаг ветра: дальше рывка вдвое, зарядов не тратит, но стоит маны
const WIND_STEP_WINDUP := 0.08
const WIND_STEP_FAR := 8.0        ## пронесёт на столько метров, если не упрётся в камень
const WIND_STEP_TIME := 0.28
const WIND_STEP_WIDE := 0.70      ## сбивает всех, кто к его пути ближе этого, не считая ширины их тела
const WIND_STEP_DAMAGE := 6.0
const WIND_STEP_PUSH := 14.0      ## вбок, м/с
const WIND_STEP_STUN := 0.25
const WIND_STEP_CHILL := 0.40     ## ледяной
static var WIND_STEP_AIMED := false ## летит туда, куда целится, а не туда, куда идёт

# ========== новые: ледяное дыхание, клыки, рой искр, рывок на себя ==========
const BREATH_START := 6.0          ## ледяное дыхание: огнемёт наоборот. Короче и шире, ранит мало, зато студит всех, кто в струе
const BREATH_COST := 31.0          ## маны в секунду
const BREATH_WINDUP := 0.24        ## вдох
const BREATH_RANGE := 4.5
const BREATH_ANGLE := 26.0         ## градусов в каждую сторону
const BREATH_DEEP := 8.0           ## двойной лёд: на столько градусов шире
const BREATH_DPS := 8.0
static var BREATH_CHILL := 0.52    ## холода в секунду: две секунды подряд, и замёрз
const BREATH_TICK := 0.10
const BREATH_COOLS := 0.9          ## столько холода в секунду огню на земле, вихрю и ледяной стене
const BREATH_TURN := 150.0         ## градусов в секунду
const BREATH_MOVE := 0.50
const SPIKES_COST := 26.0          ## ледяные клыки: иней под прицелом, через миг оттуда вырастают шипы
const SPIKES_CAST := 0.32
const SPIKES_RECOVER := 0.18
const SPIKES_MOVE := 0.40
const SPIKES_REACH := 11.0
const SPIKES_RADIUS := 1.7
static var SPIKES_DELAY := 0.6     ## от метки до удара
const SPIKES_DAMAGE := 22.0        ## щит держит
const SPIKES_CHILL := 0.60
const SPIKES_TOSS := 0.3           ## подбросило: столько он ничего не может
const SPIKES_PUSH := 4.0
const SPIKES_COOLS := 0.8          ## столько холода огню под ними
const SPIKES_STAY := 1.5           ## столько стоят
const SPIKES_RATE := 0.25          ## и пока стоят, рядом с ними стынешь: холода в секунду
const SWARM_COST := 22.0           ## рой искр: закручиваются над ладонями и летят одна за другой, сами находят врага
const SWARM_COUNT := 5
const SWARM_WINDUP := 0.36
const SWARM_EVERY := 0.10          ## столько между искрами
const SWARM_RECOVER := 0.16
const SWARM_MOVE := 0.65
const SWARM_DAMAGE := 5.0
const SWARM_MIGHT := 0.12          ## мана-снаряд искру сбивает
const SWARM_SPEED := 14.0
const SWARM_RANGE := 17.0
const SWARM_RADIUS := 0.13
const SWARM_FAN := 42.0            ## вылетают в стороны до стольких градусов
static var SWARM_TURN := 290.0     ## и доворачивают, градусов в секунду. Рывок вбок в последний миг всё ещё спасает
const SWARM_SEES := 75.0           ## дальше этого угла врага уже не видят: пролетела мимо и забыла
const PULL_COST := 16.0            ## рывок на себя: порыв наоборот
const PULL_WINDUP := 0.16
const PULL_TIME := 0.46
const PULL_RANGE := 6.5
const PULL_ANGLE := 30.0           ## градусов в каждую сторону
static var PULL_FORCE := 1.0       ## 1: притащит почти вплотную
const PULL_STOPS := 1.25           ## ближе этого к магу не подтянет
const PULL_DAMAGE := 4.0
const PULL_STUN := 0.20
const PULL_MOVE := 0.50
const PULL_LASTS := 0.18           ## столько ещё ловит то, что летит навстречу
const PULL_SLOWS := 0.55           ## чужому снаряду остаётся такая доля скорости
const PULL_VEERS := Vector2(0.6, 1.1) ## и на столько его уводит вбок, радиан
const PULL_FIRE := 4.0             ## огненный: на столько больнее, и поджигает
const PULL_CHILL := 0.40           ## ледяной: холода

# ========== режимы: цена и время ==========
static var MODE_COST := 12.0      ## включить огненный или ледяной режим
static var MODE_DRAIN := 5.0      ## и потом столько в секунду
const MODE_DRY := 1.0             ## маны осталось меньше этого: режим гаснет сам
static var MODE_GALE := 1.25       ## ветер в режиме дороже: сильный так, а дешевле GALE_CHEAP вот так
static var MODE_GALE_LITTLE := 1.12
const GALE_CHEAP := 20.0
static var MODE_REGEN := 0.85      ## и мана в режиме возвращается медленнее
static var GALE_PURE := 1.12       ## чистый ветер, без режима, колдуется быстрее
static var MODE_WIND := true      ## ветер в режиме сразу горит или морозит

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

# ---------- рыцарь с мечом: маны нет, каждый удар выдаёт замах ----------
static var KNIGHT_HP := 54.0      ## шесть мана-снарядов или один полный фаербол прямо в него
static var KNIGHT_SWIFT := 0.96   ## идёт чуть медленнее героя: отойти можно, а убежать мешает рывок
const KNIGHT_TURN := 9.0          ## радиан в секунду, пока не бьёт
const KNIGHT_DRAWN := 1.4         ## вихрь тянет его сильнее, чем мага
static var KNIGHT_STEADY := 1     ## что сбивает тяжёлый удар: 0 любое попадание, 1 только сильное, 2 ничего
static var KNIGHT_HITS_OWN := true ## меч задевает и своих
static var KNIGHTS_AT_ONCE := 2   ## сколько рыцарей бьют одновременно, остальные заходят с боков
static var KNIGHT_GUARDS := 1     ## сколько прикрывают мага, пока он заряжает сильное
static var KNIGHT_THROUGH_FIRE := 0.25 ## как часто решает идти прямо через огонь: 0 никогда, 1 всегда
static var KNIGHT_TEAM := true     ## отряд обступает со всех сторон, держится дальше заклинаний героя и наказывает его за зелья и долгие касты
static var KNIGHT_READS := true    ## видят замах героя и уходят из-под удара раньше, чем он вылетел
static var KNIGHT_HOPS := true     ## рыцарь с мечом и лучник отскакивают от сильных заклинаний. Неуязвимости в прыжке нет
const HOP_FAR := 2.7               ## чуть дальше рывка мага: иначе от волны в четыре метра шириной не уйти
const HOP_TIME := 0.19
const HOP_RECOVER := 0.10          ## и столько потом ещё стоит
const HOP_EVERY := 5.0             ## один прыжок на столько секунд: выманил, и второй удар он съест
const KNIGHT_MISSES := 0.2         ## какую долю замахов всё-таки проморгают
static var KNIGHT_DODGES := 0.6     ## от какой доли замеченных мана-снарядов отходит
const KNIGHT_FLINCH := 0.45       ## сбили замах: столько приходит в себя
const KNIGHT_REEL := 3.0          ## и на столько м/с откидывается
## windup замах, lasts меч режет, time весь удар; reach от середины рыцаря до края тела врага, angle градусов в каждую сторону;
## lock за столько до удара он уже не доворачивает, turn радиан в секунду до этого; walk во сколько раз медленнее идёт на замахе
static var BLOWS := {
	swing = {damage = 15.0, windup = 0.40, lasts = 0.10, time = 0.95, reach = 1.70, angle = 72.0, lock = 0.08, turn = 6.0, walk = 0.75, step = 2.6, push = 2.5, stagger = 0.0},
	chop = {damage = 34.0, windup = 0.95, lasts = 0.09, time = 1.80, reach = 1.95, angle = 26.0, lock = 0.24, turn = 3.2, walk = 0.35, step = 4.5, push = 7.0, stagger = 0.35},
	lunge = {damage = 15.0, windup = 0.45, lasts = 0.36, time = 1.20, reach = 1.40, angle = 50.0, lock = 0.14, turn = 5.0, walk = 0.85, step = 0.0, push = 4.5, stagger = 0.12, far = LUNGE_FAR, speed = LUNGE_SPEED},
}
static var LUNGE_EVERY := 1.5     ## чаще этого один рыцарь не рвётся, секунд
const LUNGE_SPEED := 16.5
const LUNGE_FAR := 6.0            ## рывок не дальше этого, а до близкого врага ровно столько, сколько надо

# ---------- остальные враги без магии: всё, что здесь не названо, у них как у рыцаря с мечом ----------
static var BLOWS_OF := {
	shield = {
		swing = {damage = 12.0, windup = 0.45, time = 1.05},
		bash = {damage = 8.0, windup = 0.38, lasts = 0.12, time = 0.95, reach = 1.45, angle = 50.0, lock = 0.08, turn = 5.0, walk = 0.8, step = 5.5, push = 9.0, stagger = 0.35},
		lunge = {damage = 12.0, windup = 0.55},
	},
	heavy = {
		swing = {damage = 22.0, windup = 0.58, lasts = 0.14, time = 1.25, reach = 2.35, turn = 4.0, walk = 0.6, push = 5.0, stagger = 0.15},
		chop = {damage = 46.0, windup = 1.15, time = 2.10, reach = 2.60, angle = 28.0, turn = 2.6, push = 9.0, stagger = 0.45},
		lunge = {damage = 22.0, windup = 0.62, time = 1.45, reach = 1.75, push = 7.0, stagger = 0.2},
	},
	archer = {shot = {damage = 14.0, windup = 1.10, lasts = 0.0, time = 1.50, reach = 0.0, angle = 0.0, lock = 0.20, turn = 2.6, walk = 0.25, step = 0.0, push = 3.0, stagger = 0.10}},
	# копейщик: укол достаёт дальше меча, но не того, кто уже вплотную (near). Разбег готовится долго и идёт насквозь, до конца пути
	spear = {
		swing = {damage = 14.0, windup = 0.50, lasts = 0.10, time = 1.15, reach = 2.60, near = 0.75, angle = 11.0, lock = 0.10, turn = 4.5, walk = 0.5, step = 2.0, push = 5.0, stagger = 0.0},
		bash = {damage = 8.0, windup = 0.38, lasts = 0.12, time = 0.95, reach = 1.30, angle = 55.0, lock = 0.08, turn = 5.0, walk = 0.6, step = 4.0, push = 11.0, stagger = 0.35},
		lunge = {damage = 26.0, windup = 0.95, lasts = 0.62, time = 2.57, hit_to = 2.12, reach = 1.90, angle = 22.0, lock = 0.22, turn = 3.0, walk = 0.15, push = 9.0, stagger = 0.30, far = 8.5, speed = 14.0, through = true},
	},
	spear_strong = {
		# три укола подряд: windup до первого, gap между ними
		flurry = {damage = 11.0, windup = 0.36, lasts = 0.08, gap = 0.20, cuts = 3, time = 1.00, reach = 2.70, angle = 16.0, lock = 0.07, turn = 5.0, walk = 0.55, step = 2.6, push = 2.5, stagger = 0.0},
		bash = {damage = 13.0, windup = 0.36, lasts = 0.12, time = 0.90, reach = 1.40, angle = 55.0, lock = 0.08, turn = 5.0, walk = 0.6, step = 5.0, push = 12.0, stagger = 0.40},
		lunge = {damage = 40.0, windup = 0.68, lasts = 0.62, time = 2.00, hit_to = 1.70, reach = 2.30, angle = 20.0, lock = 0.16, turn = 4.0, walk = 0.15, push = 14.0, stagger = 0.45, far = 10.5, speed = 17.0, through = true},
		throw = {damage = 40.0, windup = 0.95, lasts = 0.0, time = 1.60, reach = 0.0, angle = 0.0, lock = 0.20, turn = 3.0, walk = 0.0, step = 0.0, push = 11.0, stagger = 0.45, flies = 23.0, wide = 0.20, hard = true},
	},
	# молотобоец: размах отбрасывает так, что о стену больно, а удар в землю идёт волной (QUAKE)
	hammer = {
		swing = {damage = 26.0, windup = 0.85, lasts = 0.18, time = 1.85, reach = 2.50, angle = 95.0, lock = 0.16, turn = 2.6, walk = 0.45, step = 3.0, push = 15.0, stagger = 0.35},
		chop = {damage = 42.0, windup = 1.30, lasts = 0.10, time = 2.50, reach = 2.10, angle = 40.0, lock = 0.30, turn = 2.0, walk = 0.25, step = 7.0, push = 9.0, stagger = 0.50},
	},
	marksman = {
		shot = {damage = 13.0, windup = 0.72, lasts = 0.0, time = 1.05, reach = 0.0, angle = 0.0, lock = 0.16, turn = 3.4, walk = 0.35, step = 0.0, push = 3.0, stagger = 0.10},
		fan = {damage = 11.0, windup = 1.00, lasts = 0.0, time = 1.50, reach = 0.0, angle = 0.0, lock = 0.20, turn = 2.8, walk = 0.25, step = 0.0, push = 3.0, stagger = 0.10, spread = 13.0},
		pierce = {damage = 50.0, windup = 2.30, lasts = 0.0, time = 2.90, reach = 0.0, angle = 0.0, lock = 0.24, turn = 2.0, walk = 0.10, step = 0.0, push = 14.0, stagger = 0.50, flies = 38.0, wide = 0.20, hard = true},
	},
	thief = {swing = {damage = 6.0, windup = 0.24, lasts = 0.07, time = 0.44, reach = 1.10, angle = 55.0, lock = 0.06, turn = 9.0, walk = 0.95, step = 3.0, push = 1.0, stagger = 0.0}},
	# гоблин: удар наотмашь слабый, в прыжке вдвое сильнее. Щит не ломает ни один
	goblin = {
		swing = {damage = 5.0, windup = 0.32, lasts = 0.10, time = 0.68, reach = 1.20, angle = 75.0, lock = 0.07, turn = 7.5, walk = 0.85, step = 2.6, push = 1.5, stagger = 0.0},
		lunge = {damage = 11.0, windup = 0.42, lasts = 0.36, time = 1.25, reach = 1.10, angle = 60.0, lock = 0.12, turn = 6.0, walk = 0.35, step = 0.0, push = 4.0, stagger = 0.15, far = 4.6, speed = 12.8},
	},
	# гоблин с камнями: камень слабее стрелы и летит медленнее, зато чаще
	goblin_stone = {stone = {damage = 8.0, windup = 0.80, lasts = 0.0, time = 1.15, reach = 0.0, angle = 0.0, lock = 0.14, turn = 5.0, walk = 0.40, step = 0.0, push = 2.0, stagger = 0.10, flies = 15.0, wide = 0.14, stone = true}},
	# гоблин с луком: как лучник, только стрела чуть слабее
	goblin_archer = {shot = {damage = 12.0, windup = 0.95, lasts = 0.0, time = 1.35, reach = 0.0, angle = 0.0, lock = 0.18, turn = 3.0, walk = 0.30, step = 0.0, push = 3.0, stagger = 0.10}},
	# гоблин с кинжалом: бьёт больнее дубинки, в прыжке вонзает кинжал двумя руками
	goblin_dagger = {
		swing = {damage = 9.0, windup = 0.28, lasts = 0.09, time = 0.62, reach = 1.25, angle = 60.0, lock = 0.07, turn = 7.5, walk = 0.85, step = 2.8, push = 1.0, stagger = 0.0},
		lunge = {damage = 20.0, windup = 0.46, lasts = 0.38, time = 1.40, reach = 1.10, angle = 45.0, lock = 0.12, turn = 6.0, walk = 0.30, step = 0.0, push = 3.0, stagger = 0.20, far = 5.2, speed = 13.6},
	},
	# хобгоблин: удар на бегу ломает мана-щит. Раскрутка: turns оборотов за lasts, каждый задевает заново, drift: так быстро он при этом идёт
	hobgoblin = {
		swing = {damage = 18.0, windup = 0.52, lasts = 0.12, time = 1.15, reach = 2.05, angle = 78.0, turn = 4.5, walk = 0.65, push = 5.0, stagger = 0.12},
		chop = {damage = 32.0, windup = 1.00, time = 1.90, reach = 2.20, angle = 28.0, turn = 2.8, push = 8.0, stagger = 0.40},
		lunge = {damage = 28.0, windup = 0.58, lasts = 0.70, time = 1.95, reach = 1.60, angle = 55.0, lock = 0.14, turn = 4.5, walk = 0.20, push = 9.0, stagger = 0.35, far = 7.0, speed = 10.5},
		spin = {damage = 14.0, windup = 0.75, lasts = 1.50, turns = 3, drift = 0.95, time = 3.10, reach = 2.15, angle = 180.0, lock = 0.20, turn = 4.0, walk = 0.45, step = 0.0, push = 6.0, stagger = 0.15},
	},
	# орк. Рубка: cuts ударов через gap, последний сильнее в last раз. Прыжок бьёт по кругу reach там, где приземлился, и ломает щит.
	# Разрезы: carve, когда он режет воздух, потом следы через gap летят в героя
	orc = {
		swing = {damage = 24.0, windup = 0.62, lasts = 0.14, time = 1.35, reach = 2.55, angle = 85.0, turn = 4.0, walk = 0.6, push = 7.0, stagger = 0.18},
		chop = {damage = 42.0, windup = 1.10, time = 2.10, reach = 2.70, angle = 28.0, turn = 2.6, push = 10.0, stagger = 0.45},
		flurry = {damage = 15.0, windup = 0.58, lasts = 0.13, gap = 0.44, cuts = 3, last = 1.7, time = 1.50, reach = 2.40, angle = 75.0, lock = 0.10, turn = 3.6, walk = 0.55, step = 5.0, push = 3.5, stagger = 0.10},
		bash = {damage = 10.0, windup = 0.34, lasts = 0.12, time = 0.90, reach = 1.50, angle = 55.0, lock = 0.08, turn = 6.0, walk = 0.5, step = 3.5, push = 13.0, stagger = 0.35},
		lunge = {damage = 36.0, windup = 0.72, lasts = 0.56, time = 2.35, reach = 2.20, angle = 180.0, lock = 0.16, turn = 4.5, walk = 0.0, push = 11.0, stagger = 0.45, far = 7.5, speed = 13.0},
		cuts = {damage = 13.0, windup = 1.16, lasts = 0.50, carve = [0.36, 0.64, 0.92], gap = 0.24, time = 2.15, reach = 0.0, angle = 0.0, lock = 0.10, turn = 3.4, walk = 0.10, step = 0.0, push = 4.0, stagger = 0.15, flies = 13.5, far = 10.5, wides = [0.50, 0.50, 0.85]},
	},
	thief_strong = {swing = {damage = 7.0, windup = 0.22, lasts = 0.07, time = 0.40, reach = 1.15, angle = 55.0, lock = 0.06, turn = 9.0, walk = 0.95, step = 3.0, push = 1.0, stagger = 0.0}},
}

# щитоносец: пока не бьёт, держит щит перед собой. Сзади и сбоку он обычный рыцарь, только слабее
static var BUCKLER_HP := 45.0
const BUCKLER_SWIFT := 0.88
static var BUCKLER_TURN := 2.2         ## радиан в секунду со щитом: рывком можно забежать за спину
static var BUCKLER_ANGLE := 60.0       ## градусов в каждую сторону закрывает щит
static var BUCKLER_LETS := 0.3    ## доля урона от магии, которая проходит сквозь щит
const BUCKLER_LETS_MELEE := 0.1   ## и от ударов вблизи
const BUCKLER_BREAK_AT := 38.0    ## удар сильнее отбрасывает щит в сторону, порыв и сверло тоже
const BUCKLER_LEAK := 0.5         ## от такого удара проходит столько
const BUCKLER_REEL := 0.6         ## на столько его оглушает
const BUCKLER_OPEN := 1.6         ## и столько он открыт
static var BUCKLER_LUNGES := 2.5  ## рвётся во столько раз реже, чем рыцарь с мечом

# сильный рыцарь: больше, медленнее, меч тяжёлый и достаёт дальше
static var BRUTE_HP := 108.0
const BRUTE_SWIFT := 0.86         ## от скорости рыцаря
const BRUTE_HEFT := 1.6
const BRUTE_RADIUS := 0.50
const BRUTE_TALL := 1.20
static var BRUTE_STEADY := true   ## слабые попадания не сбивают ни один его удар
static var BRUTE_LUNGES := 1.7    ## рвётся во столько раз реже, чем рыцарь с мечом

# лучник
static var ARCHER_HP := 36.0      ## четыре мана-снаряда
const ARCHER_SWIFT := 0.92        ## догнать его можно
static var ARCHERS_AT_ONCE := 2   ## столько целятся разом
static var ARCHER_FAR := 7.5      ## на таком расстоянии хочет стоять
const ARCHER_NEAR := 4.0          ## ближе этого отбегает
const ARROW_SPEED := 25.0
const ARROW_RADIUS := 0.10
const ARROW_RANGE := 24.0
const ARROW_BURNS := 0.8          ## столько метров над горящей землёй, и она сгорела
# копейщик: щит как у щитоносца, но на уколе открыт
static var SPEAR_HP := 45.0
static var SPEAR_STRONG_HP := 99.0
const SPEAR_STRONG_SWIFT := 0.94
const SPEAR_STRONG_LUNGES := 1.1         ## рвётся вдвое чаще обычного копейщика
const SPEAR_STRONG_HEFT := 1.4
const SPEAR_STRONG_RADIUS := 0.46
const SPEAR_STRONG_TALL := 1.16
static var LANCE_TURN := 0.85            ## так быстро правит на разбеге, радиан в секунду; 0: только прямо
const LANCE_SEES := 50.0                 ## кто дальше этого угла от его пути, за тем не поворачивает
const SPEAR_SWIFT := 0.86
const SPEAR_STANDS := 2.3                ## на таком расстоянии от героя хочет стоять
const SPEAR_LUNGES := 2.4
const SPEAR_CRASH := 1.4                 ## врезался в стену на разбеге: столько оглушён
static var SPEAR_THROW_AT := 0.05        ## сильный бросает копьё, когда здоровья осталась такая доля; 0 никогда

# молотобоец
static var HAMMER_HP := 135.0
const HAMMER_SWIFT := 0.74
const HAMMER_HEFT := 2.0
const HAMMER_OWN := 0.5                  ## своих задевает вполсилы
static var HAMMER_MIGHT := 0.6           ## сила его ударов против летящих заклинаний, 1 это полный фаербол. 0: не сбивает
const QUAKE_AHEAD := 1.5                 ## волна идёт от места удара в стольких метрах перед ним
static var QUAKE_RADIUS := 3.0
const QUAKE_TIME := 0.22                 ## и расходится за столько секунд
const QUAKE_EDGE := 0.6                  ## доля урона на краю

# сильный лучник
static var MARKSMAN_HP := 63.0
const MARKSMAN_HOP := 1.3                ## чаще этого не кувыркается
static var MARKSMAN_EVERY := 4           ## каждый такой выстрел тяжёлый, остальные обычные и веером
const MARKSMAN_STILL := 0.30             ## герой в среднем медленнее этой доли бега: стоит на месте
const MARKSMAN_PUNISHES := 0.75          ## и по стоящему с такой вероятностью бьёт тяжёлой вне очереди
const ROLL_FAR := 3.8                    ## кувырок от близкого героя
const ROLL_TIME := 0.38
const ROLL_NOCKED := 0.30                ## после него выстрел готов на столько секунд раньше
const CHARGED_BREAKS := 0.85             ## тяжёлая стрела гасит магию не сильнее этого, 1 это почти полный фаербол. Полностью заряженная её останавливает
static var CHARGED_TAKES := true         ## и забирает огонь и лёд, сквозь которые пролетела
const CHARGED_CHILL := 0.70              ## столько холода несёт ледяная
const ARROW_PIERCES := 0.32              ## копьё сбивает в полёте всё слабее этого и летят дальше

# вор
static var THIEF_HP := 32.0
static var THIEF_STRONG_HP := 58.0
const THIEF_SWIFT := 1.10
const THIEF_STRONG_SWIFT := 1.18
const THIEF_HOPS := 2                    ## рывков подряд
static var THIEF_REST := 3.0             ## потом столько секунд ни одного
static var POISON_DPS := 2.0             ## отравленный кинжал; 0: без яда
const POISON_TIME := 4.0
const POISON_TICK := 0.5
static var SMOKE_TIME := 4.5             ## столько его не видно после шашки; 0: шашек нет
const SMOKE_EVERY := 11.0
const SMOKE_WIDE := 3.2                  ## радиус облака
const SMOKE_THROW := 0.30                ## бросок шашки под ноги

# гоблин с дубинкой: мелкий, быстрый и совсем слабый
static var GOBLIN_HP := 18.0             ## два мана-снаряда
static var GOBLIN_SWIFT := 1.16          ## от скорости рыцаря: чуть быстрее героя
const GOBLIN_TALL := 0.72
const GOBLIN_RADIUS := 0.34
const GOBLIN_HEFT := 0.7                 ## лёгкий: ветер и толчки кидают его дальше
static var GOBLIN_LEAPS := 2.0           ## прыгает во столько раз реже, чем рыцарь рвётся
static var GOBLIN_HOP_EVERY := 2.4       ## отскакивает не чаще; 999: не умеет
const GOBLIN_HOP_FAR := 2.1
const GOBLIN_HOP_TIME := 0.17
static var STONE_HP := 18.0              ## гоблин с камнями: столько же
const STONE_SWIFT := 1.08                ## бежит как герой: догонит его только рывок
const STONE_HOP_EVERY := 4.0
const STONE_DROPS := 1.35                ## камень падает, пролетев во столько раз дальше того места, куда метил
# гоблины покрупнее, с луком и с кинжалом: между мелким и хобгоблином
static var SHAMAN_SLOW := 1.7            ## во столько раз дольше обычного мага колдует
const SHAMAN_HP := 45.0                  ## пять мана-снарядов, но сначала щит
const SHAMAN_MANA := 1.5                 ## запас во столько раз больше, чем у героя
const SHAMAN_REGEN := 0.25               ## и возвращается на столько быстрее
const SHAMAN_MERCY := 0.6                ## какую долю урона получают свои, если он промахнулся
const SHAMAN_STICK: Array[float] = [4.0, 4.0, 7.0]
static var SHAMAN_GUARDS := 4            ## больше стольких вокруг него не встанет
const SHAMAN_CIRCLE := 5.0               ## докуда достают его лечение и ярость, метры
static var SHAMAN_HEAL := 20.0           ## столько здоровья получает каждый гоблин в круге и он сам: два мана-снаряда; 0: не лечит
const SHAMAN_HEAL_COST := 30.0
const SHAMAN_HEAL_CAST := 1.30           ## и ещё умножить на SHAMAN_SLOW. Долго: за это время гоблины сбегаются в круг
const SHAMAN_RAGE_COST := 25.0
const SHAMAN_RAGE_CAST := 1.20
const SHAMAN_CALLS := 14.0               ## с такого расстояния гоблины идут в круг
const SHAMAN_HURT := 0.6                 ## на лечение идут те, у кого здоровья меньше этой доли
static var SHAMAN_HELPS := 5             ## между лечением и яростью хотя бы столько огненных заклинаний
static var SHAMAN_HELP_REST := 1.0       ## и во столько раз дольше обычного отдыхает от них
const SHAMAN_AFTER := 0.25               ## столько после них стоит с поднятой палкой
static var RAGE_TIME := 8.0              ## гоблины в ярости; 0: не злит
const RAGE_DAMAGE := 1.5
const RAGE_PACE := 1.3                   ## удары и паузы между ними короче во столько раз
const RAGE_SWIFT := 1.25
const RAGE_MORE := 1                     ## и на столько больше гоблинов бьют разом
static var BIG_GOBLIN_HP := 36.0         ## четыре мана-снаряда
const BIG_GOBLIN_TALL := 0.88
const BIG_GOBLIN_RADIUS := 0.38
const BIG_GOBLIN_HEFT := 0.9
const GOBLIN_ARCHER_SWIFT := 1.0
const GOBLIN_DAGGER_SWIFT := 1.12
static var GOBLIN_DAGGER_LEAPS := 1.4    ## прыгает чаще мелкого
static var HOB_HP := 90.0                ## хобгоблин: десять мана-снарядов
const HOB_SWIFT := 0.94
const HOB_TALL := 1.04
const HOB_RADIUS := 0.44
const HOB_HEFT := 1.4
const HOB_OWN := 0.5                     ## своих дубиной задевает вполсилы
static var HOB_LUNGES := 2.6             ## бьёт на бегу во столько раз реже, чем рыцарь рвётся
static var HOB_SPINS := 0.28             ## доля раскруток среди ударов вблизи; 0: не крутится
const HOB_SPIN_FROM := 3.4               ## с такого расстояния до героя раскручивается заранее и идёт на него
const HOB_SPIN_EVERY := 7.0              ## и так не чаще
static var ORC_HP := 162.0               ## орк: восемнадцать мана-снарядов
const ORC_SWIFT := 0.90
const ORC_TALL := 1.28
const ORC_RADIUS := 0.56
const ORC_HEFT := 2.4
const ORC_OWN := 0.5                     ## своих тесаком задевает вполсилы
static var ORC_POISE := 75.0             ## столько урона надо нанести почти подряд, чтобы сбить его удар
const ORC_POISE_BACK := 14.0             ## и столько этого урона он забывает за секунду
const ORC_REELS := 1.1                   ## зато, если сбили, приходит в себя не меньше этого
static var ORC_LEAPS := 3.4              ## прыгает во столько раз реже, чем рыцарь рвётся
const ORC_FLURRIES := 0.35               ## доля рубки с шагом среди ударов вблизи
static var ORC_CUTS_EVERY := 6.0         ## режет воздух не чаще; 0: не режет
const ORC_CUTS_FROM := Vector2(3.2, 9.0) ## и только с такого расстояния
const ORC_SHOVE_EVERY := 4.0             ## отпихивает кулаком того, кто вплотную, не чаще
static var GOBLIN_PACK := 1              ## когда гоблинов трое и больше, разом бьют на столько больше

const ARROW_MEETS := 0.30         ## в воздухе снаряд сбивает стрелу, пройдя от неё ближе этого, не считая своего размера

# ---------- точность: вовремя нажатый щит и рывок, только у героя ----------
static var PERFECT_SHIELD := 0.15 ## столько секунд после нажатия щит идеальный. 0: не бывает
static var PERFECT_DODGE := 0.15  ## рывок идеальный, если удар пришёл бы не позже этого
const PERFECT_REST := 0.4         ## нажал чаще: точностью не считается
static var PERFECT_RETURNS := true ## снаряды летят назад
static var PERFECT_MANA := 8.0    ## столько маны сверх цены щита. 0: и цена не возвращается
static var DODGE_DASH := 1.0      ## сколько зарядов рывка возвращает
static var DODGE_MANA := 5.0
static var DODGE_RUSH := 1.3      ## во столько раз быстрее ходит потом
const DODGE_RUSH_TIME := 1.5
# время: замирает и замедляется для всех разом, на урон и расстояния не влияет
static var HIT_STOPS := 0.5       ## во сколько раз длиннее обычные стоп-кадры от ударов
const FULL_AT := 0.97             ## с такого заряда атака считается полной
static var FULL_STOP := 0.09      ## стоп-кадр, когда герой попал полностью заряженной атакой, секунд
static var BLAST_STOP := 1.0      ## во сколько раз длиннее таймстоп от взрыва; сам он от 0,03 до 0,09 с. 0: его нет
static var BREAK_STOP := 0.09     ## таймстоп, когда сломали мана-щит, секунд
static var BREAK_SLOW := 1.0      ## и во сколько раз длиннее замедление после него
static var SLOW_MO := 1.0         ## во сколько раз длиннее замедления. 0: их нет
static var BIG_MOMENTS := true    ## замедлять ли редкие мощные события
static var HUSH := true           ## глохнет ли звук при замедлении

# ---------- удобство управления ----------
const INPUT_BUFFER := 0.18        ## нажал чуть раньше срока: действие не теряется

static func drill_damage(c: float) -> float: return lerpf(DRILL_DAMAGE_MIN, DRILL_DAMAGE, pow(c, 1.4))
static func drill_speed(c: float) -> float: return lerpf(DRILL_SPEED_MIN, DRILL_SPEED, c)
static func fireball_damage(c: float) -> float:
	return lerpf(FIREBALL_DAMAGE_MIN, FIREBALL_DAMAGE_MAX, pow(c, 1.35))
static func fireball_blast(c: float) -> float:
	return lerpf(FIREBALL_BLAST_MIN, FIREBALL_BLAST_MAX, c)
static func fireball_radius(c: float) -> float:
	return lerpf(FIREBALL_RADIUS_MIN, FIREBALL_RADIUS_MAX, c)
static func fireball_speed(c: float) -> float:
	return lerpf(FIREBALL_SPEED_MIN, FIREBALL_SPEED_MAX, c)
