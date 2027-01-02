class_name Rules
## Правила боя, которые можно менять прямо в игре. Строка: один переключатель. Вариант: набор чисел для Balance.
## Первый вариант в каждой строке всегда такой, как было в версии 0.1.2.
## Меняются сразу и для героя, и для мага, кроме возврата рывка: он у каждого свой.

const WIND := "Ветер"                  ## появился в 0.4.0, поэтому первый вариант здесь просто предлагаемый
const PHYSICS := "Физика"              ## как стихии действуют друг на друга, появилась после 0.9.6
const FOES := "Маги"
const ICE := "Лёд"                     ## появились в 0.8.0
const MODES := "Режимы"
const MORE := "Новые скиллы"
const STYLE := "Стиль"                 ## появились после 0.9.1
const KNIGHTS := "Рыцари"              ## появились в 0.5.0, первый вариант здесь тоже предлагаемый

## id, раздел, название, варианты [подпись, числа], какой предлагаю
const TABLE: Array[Array] = [
	["wind_ball", PHYSICS, "Ветер против фаербола", [
		["решает сила", {WIND_CLASH = true, WIND_BALL = 0}],
		["всегда взрыв, как было", {WIND_CLASH = true, WIND_BALL = 1}],
		["огонь растёт", {WIND_CLASH = true, WIND_BALL = 2}],
		["ветер съедает", {WIND_CLASH = true, WIND_BALL = 3}],
		["пролетают", {WIND_CLASH = false, WIND_BALL = 0}]], 0, "По силе: слабый ветер раздувает шар, равный взрывает, сильный задувает и сам загорается"],
	["wind_even", PHYSICS, "Когда силы равны", [
		["обычно", {WIND_EVEN = Vector2(0.6, 1.6)}],
		["редко", {WIND_EVEN = Vector2(0.8, 1.25)}],
		["часто", {WIND_EVEN = Vector2(0.35, 2.5)}]], 0, "Насколько часто ветер с фаерболом дают взрыв, если решает сила"],
	["wind_own", PHYSICS, "Свой фаербол и свой ветер", [
		["как с чужим", {WIND_OWN = 0}],
		["всегда взрыв, как было", {WIND_OWN = 1}],
		["не замечают", {WIND_OWN = 2}]], 0, "Можно догнать свой шар разрезом, чтобы он вырос, или волной, чтобы взорвать его раньше"],
	["fan_ball", PHYSICS, "Раздутый чужой фаербол", [
		["растёт", {FAN_BALL = 0}],
		["глотает ветер, не растёт", {FAN_BALL = 1}],
		["растёт и уходит вбок", {FAN_BALL = 2}]], 0, "Что будет, если ударить слабым ветром по сильному шару врага"],
	["drill_ball", PHYSICS, "Сверло и фаербол", [
		["пролетает насквозь", {DRILL_THROUGH = true}],
		["как остальной ветер", {DRILL_THROUGH = false}]], 0, "Насквозь: загорается, теряет часть силы и летит дальше, а шар взрывается у него за спиной"],
	["ground_fan", PHYSICS, "Порыв по горящей земле", [
		["ползёт и бьёт волной", {GROUND_FAN = 0}],
		["только волна, как было", {GROUND_FAN = 1}],
		["только ползёт", {GROUND_FAN = 2}],
		["тухнет", {GROUND_FAN = 3}]], 0, "Огонь перебирается по ветру на пару метров и там горит столько же"],
	["embers", PHYSICS, "Догорающий огонь на ветру", [
		["тухнет в последнюю секунду", {EMBERS = 1.0}],
		["в последние две", {EMBERS = 2.0}],
		["не тухнет, как было", {EMBERS = 0.0}]], 0, "Порыв, разрез и ураган задувают землю, которой гореть осталось совсем чуть-чуть"],
	["steam", PHYSICS, "Пар от огня и льда", [
		["мешает целиться", {STEAM = 2.5}],
		["и висит дольше", {STEAM = 4.5}],
		["только картинка, как было", {STEAM = 0.0}]], 0, "Маги и лучники сквозь облако промахиваются, ветер и взрывы его разгоняют"],
	["fire_ice", PHYSICS, "Горящая земля на льду", [
		["догорает быстрее", {FIRE_ON_ICE = true}],
		["горит как было", {FIRE_ON_ICE = false}]], 0, "Огонь топит лёд, но и сам на это тратится"],
	["shock", PHYSICS, "Волна сильного взрыва", [
		["сносит всё слабое", {SHOCK = 0}],
		["только снаряды", {SHOCK = 1}],
		["никого, как было", {SHOCK = 2}]], 0, "Слабые снаряды рядом пропадают, мелкий огонь вокруг гаснет, вихри отбрасывает"],
	["fb_charge", "Фаербол", "Полный заряд", [
		["1,5 с", {FIREBALL_CHARGE = 1.5}],
		["1,1 с", {FIREBALL_CHARGE = 1.1}],
		["0,8 с", {FIREBALL_CHARGE = 0.8}]], 1],
	["fb_fly", "Фаербол", "Летит", [
		["медленно", {FIREBALL_SPEED_MIN = 14.0, FIREBALL_SPEED_MAX = 11.5}],
		["быстрее", {FIREBALL_SPEED_MIN = 17.0, FIREBALL_SPEED_MAX = 15.0}],
		["быстро", {FIREBALL_SPEED_MIN = 20.0, FIREBALL_SPEED_MAX = 19.0}]], 1],
	["fb_near", "Фаербол", "Взрыв рядом с врагом", [
		["нет", {FIREBALL_NEAR = 0.0}],
		["вплотную", {FIREBALL_NEAR = 0.4}],
		["издалека", {FIREBALL_NEAR = 0.9}]], 2],
	["fb_backfire", "Фаербол", "Сбили заряд", [
		["пропал", {FIREBALL_BACKFIRE = false}],
		["взорвался в руках", {FIREBALL_BACKFIRE = true}]], 0],
	["pl_speed", "Столб огня", "Взрыв после нажатия", [
		["1 с", {PILLAR_CAST = 0.42, PILLAR_DELAY = 0.62}],
		["0,7 с", {PILLAR_CAST = 0.25, PILLAR_DELAY = 0.45}],
		["0,5 с", {PILLAR_CAST = 0.18, PILLAR_DELAY = 0.32}],
		["1,2 с", {PILLAR_CAST = 0.25, PILLAR_DELAY = 0.95}]], 3],
	["pl_size", "Столб огня", "Ширина", [
		["3,5 м", {PILLAR_RADIUS = 1.75}],
		["4,6 м", {PILLAR_RADIUS = 2.3}]], 1],
	["pl_burn", "Столб огня", "Земля горит, стенка", [
		["1,7 с", {PILLAR_BURN_TIME = 1.7}],
		["3 с", {PILLAR_BURN_TIME = 3.0}],
		["5 с", {PILLAR_BURN_TIME = 5.0}]], 2],
	["pl_wall", "Столб огня", "Снаряды сквозь огонь", [
		["пролетают", {FIRE_STOPS_BOLTS = false}],
		["сгорают", {FIRE_STOPS_BOLTS = true}]], 1],
	["pl_cost", "Столб огня", "Цена", [
		["28 маны", {PILLAR_COST = 28.0}],
		["22", {PILLAR_COST = 22.0}],
		["16", {PILLAR_COST = 16.0}]], 1],
	["pl_shield", "Столб огня", "Мана-щит от него", [
		["держит", {PILLAR_BREAKS_SHIELD = false}],
		["ломается", {PILLAR_BREAKS_SHIELD = true}]], 1],
	["bolt_speed", "Мана-снаряд", "Летит", [
		["18 м/с", {BOLT_SPEED = 18.0}],
		["22 м/с", {BOLT_SPEED = 22.0}],
		["26 м/с", {BOLT_SPEED = 26.0}]], 1],
	["bolt_turn", "Мана-снаряд", "Доворачивает к врагу", [
		["нет", {BOLT_TURN = 0.0}],
		["слегка", {BOLT_TURN = 25.0}],
		["сильно", {BOLT_TURN = 60.0}]], 1],
	["bolt_slow", "Мана-снаряд", "Три подряд", [
		["просто урон", {BOLT_SLOWS = false}],
		["замедляют", {BOLT_SLOWS = true}]], 0],
	["flame_dps", "Огнемёт", "Урон в секунду", [
		["19", {FLAME_DPS = 19.0}],
		["15", {FLAME_DPS = 15.0}],
		["12", {FLAME_DPS = 12.0}]], 1],
	["flame_range", "Огнемёт", "Дальность", [
		["6,4 м", {FLAME_RANGE = 6.4}],
		["5,2 м", {FLAME_RANGE = 5.2}],
		["4,2 м", {FLAME_RANGE = 4.2}]], 0],
	["fists", "Кулаки", "Урон трёх ударов", [
		["4 + 4 + 8", {PUNCH_DAMAGE = [4.0, 4.0, 8.0]}],
		["2 + 2 + 4", {PUNCH_DAMAGE = [2.0, 2.0, 4.0]}],
		["1 + 1 + 1", {PUNCH_DAMAGE = [1.0, 1.0, 1.0]}]], 1],
	["walk", "Движение", "Ходьба", [
		["5,4 м/с", {SPEED = 5.4}],
		["4,6 м/с", {SPEED = 4.6}],
		["3,9 м/с", {SPEED = 3.9}]], 1],
	["dash", "Движение", "Длина рывка", [
		["4 м", {DASH_DISTANCE = 4.0, DASH_TIME = 0.20}],
		["3 м", {DASH_DISTANCE = 3.0, DASH_TIME = 0.17}],
		["2,2 м", {DASH_DISTANCE = 2.2, DASH_TIME = 0.14}]], 2],
	["dash_back", "Движение", "Твой рывок возвращается", [
		["2,4 с", {DASH_RECHARGE = 2.4}],
		["3,5 с", {DASH_RECHARGE = 3.5}],
		["5 с", {DASH_RECHARGE = 5.0}]], 0],
	["dash_foe", "Движение", "Рывок мага возвращается", [
		["2,4 с", {DASH_RECHARGE_FOE = 2.4}],
		["3,5 с", {DASH_RECHARGE_FOE = 3.5}],
		["5 с", {DASH_RECHARGE_FOE = 5.0}]], 1],
	["foe_edge", FOES, "Архимаг", [
		["мягче", {FOE_EDGE = 0.0}],
		["сложный", {FOE_EDGE = 0.5}],
		["злее", {FOE_EDGE = 1.0}]], 1],
	["foe_gait", FOES, "Повадки", [
		["одинаковые", {FOE_GAIT = false}],
		["у стихий разные", {FOE_GAIT = true}]], 1],
	["foe_mates", FOES, "По своим, если их много", [
		["вполсилы", {FOE_MATES = 0.5}],
		["в полную", {FOE_MATES = 1.0}],
		["не ранят", {FOE_MATES = 0.0}]], 0],
	["foe_kit", FOES, "Новые скиллы магов", [
		["никогда", {FOE_KIT = 0}],
		["каждый бой", {FOE_KIT = 1}],
		["после победы", {FOE_KIT = 2}]], 2],
	["foe_ice", FOES, "Маг льда умеет", [
		["четыре скилла", {FOE_ICE_ALL = false}],
		["все ледяные", {FOE_ICE_ALL = true}]], 0],
	["mage_look", FOES, "Облик", [
		["прежний", {MAGE_MEN = false}],
		["новый, мужчины", {MAGE_MEN = true}]], 1],
	["wind_fire", WIND, "Ветер и огонь", [
		["раздувают друг друга", {WIND_FEEDS_FIRE = true}],
		["сами по себе", {WIND_FEEDS_FIRE = false}]], 0],
	["vx_boom", WIND, "Фаербол в вихрь", [
		["сильный взрывает, по заряду", {VORTEX_BOOM_AT = 0.4}],
		["только полный", {VORTEX_BOOM_AT = 0.97}],
		["поджигает", {VORTEX_BOOM_AT = 9.0}],
		["любой взрывает", {VORTEX_BOOM_AT = 0.0}]], 0],
	["vx_merge", WIND, "Два вихря встретились", [
		["сливаются", {VORTEX_MERGE = true}],
		["проходят насквозь", {VORTEX_MERGE = false}]], 0],
	["vx_size", WIND, "Взрыв вихря", [
		["6 м", {VORTEX_BOOM_SIZE = 2.0}],
		["4,5 м", {VORTEX_BOOM_SIZE = 1.5}],
		["7,5 м", {VORTEX_BOOM_SIZE = 2.5}]], 0],
	["vx_bolts", WIND, "Мана-снаряд в вихрь", [
		["минус 1 с", {VORTEX_EATS_BOLTS = true, BOLT_EATS_VORTEX = 1.0}],
		["пролетает", {VORTEX_EATS_BOLTS = false, BOLT_EATS_VORTEX = 0.0}],
		["пропадает", {VORTEX_EATS_BOLTS = true, BOLT_EATS_VORTEX = 0.0}]], 0],
	["vx_pull", WIND, "Вихрь тянет", [
		["несильно", {VORTEX_PULL = 14.0, VORTEX_REACH = 4.5}],
		["сильнее", {VORTEX_PULL = 24.0, VORTEX_REACH = 5.5}],
		["только вплотную", {VORTEX_PULL = 13.0, VORTEX_REACH = 2.3}]], 0],
	["vx_bend", WIND, "Вихрь и снаряды", [
		["притягивает", {VORTEX_BEND = 2.2}],
		["не трогает", {VORTEX_BEND = 0.0}]], 0],
	["recoil", WIND, "Порыв толкает и тебя", [
		["чуть-чуть", {GUST_RECOIL = 8.5}],
		["сильнее", {GUST_RECOIL = 14.0}],
		["нет", {GUST_RECOIL = 0.0}]], 0],
	["slam", WIND, "Отбросило в камень", [
		["урон, оглушён", {GUST_PUSH = 38.0, SLAM_AT = 6.0}],
		["ничего", {GUST_PUSH = 17.0, SLAM_AT = 999.0}]], 0],
	["brace", WIND, "О камень подряд", [
		["нет, упрётся на 3 с", {BRACE_TIME = 3.0}],
		["можно", {BRACE_TIME = 0.0}]], 0],
	["vx_speed", WIND, "Вихрь идёт", [
		["3,2 м/с", {VORTEX_SPEED = 3.2}],
		["4,2 м/с", {VORTEX_SPEED = 4.2}],
		["2 м/с", {VORTEX_SPEED = 2.0}]], 0],
	["vx_turn", WIND, "Вихрь за врагом", [
		["слегка", {VORTEX_TURN = 45.0}],
		["нет, прямо", {VORTEX_TURN = 0.0}],
		["цепко", {VORTEX_TURN = 110.0}]], 0],
	["vx_life", WIND, "Вихрь живёт", [
		["6 с", {VORTEX_LIFE = 6.0}],
		["9 с", {VORTEX_LIFE = 9.0}],
		["4 с", {VORTEX_LIFE = 4.0}]], 0],
	["blade_far", WIND, "Разрез достаёт", [
		["на 7 м", {BLADE_RANGE = 7.0}],
		["на 9 м", {BLADE_RANGE = 9.0}],
		["на 5 м", {BLADE_RANGE = 5.0}]], 0],
	["gust_turn", WIND, "Порыв и снаряды", [
		["летят обратно", {GUST_TURNS = true}],
		["не трогает", {GUST_TURNS = false}]], 0],
	["drill_pierce", WIND, "Сверло ломает щит", [
		["с четверти", {DRILL_HEAVY_AT = 0.25}],
		["с любого", {DRILL_HEAVY_AT = 0.0}],
		["с 60 %", {DRILL_HEAVY_AT = 0.6}]], 0],
	["kn_hp", KNIGHTS, "Мана-снарядов на рыцаря", [
		["6", {KNIGHT_HP = 54.0}],
		["5", {KNIGHT_HP = 45.0}],
		["8", {KNIGHT_HP = 72.0}]], 0],
	["kn_steady", KNIGHTS, "Тяжёлый удар сбивает", [
		["только сильное", {KNIGHT_STEADY = 1}],
		["любое", {KNIGHT_STEADY = 0}],
		["ничего", {KNIGHT_STEADY = 2}]], 0],
	["kn_lunge", KNIGHTS, "Рывок с выпадом", [
		["часто", {LUNGE_EVERY = 1.5}],
		["реже", {LUNGE_EVERY = 3.5}],
		["нет", {LUNGE_EVERY = 9999.0}]], 0],
	["kn_speed", KNIGHTS, "Ходят", [
		["чуть медленнее тебя", {KNIGHT_SWIFT = 0.96}],
		["заметно медленнее", {KNIGHT_SWIFT = 0.85}]], 0],
	["kn_once", KNIGHTS, "Бьют разом", [
		["двое", {KNIGHTS_AT_ONCE = 2}],
		["один", {KNIGHTS_AT_ONCE = 1}],
		["трое", {KNIGHTS_AT_ONCE = 3}]], 0],
	["kn_guard", KNIGHTS, "Прикрывают мага", [
		["один", {KNIGHT_GUARDS = 1}],
		["двое", {KNIGHT_GUARDS = 2}],
		["никто", {KNIGHT_GUARDS = 0}]], 0],
	["kn_fire", KNIGHTS, "Через огонь", [
		["иногда", {KNIGHT_THROUGH_FIRE = 0.25}],
		["никогда", {KNIGHT_THROUGH_FIRE = 0.0}],
		["всегда", {KNIGHT_THROUGH_FIRE = 1.0}]], 0],
	["kn_own", KNIGHTS, "Меч задевает своих", [
		["да", {KNIGHT_HITS_OWN = true}],
		["нет", {KNIGHT_HITS_OWN = false}]], 0],
	["bk_lets", KNIGHTS, "Щит рыцаря пропускает", [
		["треть урона", {BUCKLER_LETS = 0.3}],
		["ничего", {BUCKLER_LETS = 0.0}],
		["половину", {BUCKLER_LETS = 0.5}]], 0],
	["br_hp", KNIGHTS, "Снарядов на сильного", [
		["12", {BRUTE_HP = 108.0}],
		["9", {BRUTE_HP = 81.0}],
		["16", {BRUTE_HP = 144.0}]], 0],
	["br_steady", KNIGHTS, "Сильного рыцаря сбивает", [
		["только сильное", {BRUTE_STEADY = true}],
		["как всех", {BRUTE_STEADY = false}]], 0],
	["ar_once", KNIGHTS, "Лучники целятся разом", [
		["двое", {ARCHERS_AT_ONCE = 2}],
		["один", {ARCHERS_AT_ONCE = 1}],
		["все", {ARCHERS_AT_ONCE = 99}]], 0],
	["ar_far", KNIGHTS, "Лучник держится", [
		["в 7,5 м", {ARCHER_FAR = 7.5}],
		["в 9 м", {ARCHER_FAR = 9.0}],
		["в 6 м", {ARCHER_FAR = 6.0}]], 0],
	["cold_time", ICE, "Замёрзший стоит", [
		["1,2 с", {FREEZE_TIME = 1.2}],
		["0,8 с", {FREEZE_TIME = 0.8}],
		["1,8 с", {FREEZE_TIME = 1.8}]], 0],
	["cold_again", ICE, "Снова замёрзнет через", [
		["4 с", {FREEZE_AGAIN = 4.0}],
		["2 с", {FREEZE_AGAIN = 2.0}],
		["7 с", {FREEZE_AGAIN = 7.0}]], 0],
	["cold_crack", ICE, "Удар по замёрзшему больнее", [
		["в 1,4 раза", {CRACK_DAMAGE = 1.4}],
		["нет", {CRACK_DAMAGE = 1.0}],
		["вдвое", {CRACK_DAMAGE = 2.0}]], 0],
	["cold_wind", ICE, "Лёд и ветер", [
		["смешиваются", {WIND_TAKES_ICE = true}],
		["сами по себе", {WIND_TAKES_ICE = false}]], 0],
	# === лёд, снаряды ===
	["beam_cold", MORE, "Ледяной луч морозит за", [
		["2 с", {ICE_BEAM_CHILL = 0.55}],
		["1,3 с", {ICE_BEAM_CHILL = 0.8}],
		["3 с", {ICE_BEAM_CHILL = 0.35}]], 0],
	["shackles_hold", MORE, "Оковы держат ноги", [
		["до 2,4 с", {SHACKLES_BIND = Vector2(0.8, 2.4)}],
		["до 1,6 с", {SHACKLES_BIND = Vector2(0.6, 1.6)}],
		["до 3,2 с", {SHACKLES_BIND = Vector2(1.0, 3.2)}]], 0],
	["shackles_break", MORE, "Оковы ломают щит", [
		["с четверти заряда", {SHACKLES_HEAVY_AT = 0.25}],
		["полные", {SHACKLES_HEAVY_AT = 1.0}],
		["нет", {SHACKLES_HEAVY_AT = 9.0}]], 0],
	["ice_traces", MORE, "Ледяные снаряды оставляют следы", [
		["да, раскол их взрывает", {ICE_TRACES = true}],
		["нет", {ICE_TRACES = false}]], 0],
	["shatter_eats", MORE, "Раскол съедает холод", [
		["да", {SHATTER_EATS = true}],
		["нет, можно повторить", {SHATTER_EATS = false}]], 0],
	# === лёд, земля ===
	["wall_life", MORE, "Ледяная стена стоит", [
		["9 с", {WALL_LIFE = 9.0}],
		["6 с", {WALL_LIFE = 6.0}],
		["14 с", {WALL_LIFE = 14.0}]], 0],
	["frost_life", MORE, "Наледь лежит", [
		["5 с", {FROST_LIFE = 5.0}],
		["3 с", {FROST_LIFE = 3.0}],
		["8 с", {FROST_LIFE = 8.0}]], 0],
	["chill_drain", MORE, "Холод вокруг тянет ману", [
		["13 в секунду", {CHILL_DRAIN = 13.0}],
		["9 в секунду", {CHILL_DRAIN = 9.0}],
		["17 в секунду", {CHILL_DRAIN = 17.0}]], 0],
	["breath_cold", MORE, "Ледяное дыхание морозит за", [
		["2 с", {BREATH_CHILL = 0.52}],
		["1,3 с", {BREATH_CHILL = 0.8}],
		["3 с", {BREATH_CHILL = 0.35}]], 0],
	["spikes_wait", MORE, "Ледяные клыки бьют через", [
		["0,6 секунды", {SPIKES_DELAY = 0.6}],
		["0,45 секунды", {SPIKES_DELAY = 0.45}],
		["0,8 секунды", {SPIKES_DELAY = 0.8}]], 0],
	# === огонь ===
	["fw_bolts", MORE, "Снаряд сквозь стену огня", [["сгорает", {FIREWALL_EATS = true}], ["пролетает", {FIREWALL_EATS = false}]], 0],
	["shots_meet", MORE, "Чужие снаряды в воздухе", [
		["гасят друг друга", {SHOTS_MEET = true, FIRERING_EATS = true}],
		["пролетают", {SHOTS_MEET = false, FIRERING_EATS = false}]], 0],
	["fw_burn", MORE, "Стена огня горит", [["4,5 секунды", {FIREWALL_BURN = 4.5}], ["3 секунды", {FIREWALL_BURN = 3.0}], ["7 секунд", {FIREWALL_BURN = 7.0}]], 0],
	["mt_fall", MORE, "Метеор падает", [["0,85 секунды", {METEOR_FALL = 0.85}], ["1,1 секунды", {METEOR_FALL = 1.1}], ["0,7 секунды", {METEOR_FALL = 0.7}]], 0],
	["shield_more", MORE, "Щит ломают ещё", [
		["взмах, рассечение, кольцо, феникс", {CUTS_BREAK = true, FIRERING_BREAKS = true, PHOENIX_BREAKS = true}],
		["нет, как было", {CUTS_BREAK = false, FIRERING_BREAKS = false, PHOENIX_BREAKS = false}]], 0],
	["px_dash", MORE, "Жар феникса тратит рывок", [["нет", {PHOENIX_DASH = false}], ["да", {PHOENIX_DASH = true}]], 0],
	# === ветер ===
	["hurricane_eats", MORE, "Ураган и снаряды", [
		["гасит, фаербол бросает", {HURRICANE_EATS = true}],
		["снаряды проходят", {HURRICANE_EATS = false}]], 0],
	["wind_step_way", MORE, "Шаг ветра несёт", [
		["туда, куда идёшь", {WIND_STEP_AIMED = false}],
		["туда, куда целишься", {WIND_STEP_AIMED = true}]], 0],
	["swarm_turn", MORE, "Рой искр доворачивает", [
		["сильно", {SWARM_TURN = 290.0}],
		["слабо", {SWARM_TURN = 150.0}]], 0],
	["pull_force", MORE, "Рывок на себя тащит", [
		["почти вплотную", {PULL_FORCE = 1.0}],
		["на полпути", {PULL_FORCE = 0.55}]], 0],
	# === режимы и правки ветра ===
	["mode_cost", MODES, "Режим стоит", [
		["5 маны в секунду", {MODE_COST = 12.0, MODE_DRAIN = 5.0}],
		["ничего", {MODE_COST = 0.0, MODE_DRAIN = 0.0}],
		["9 в секунду", {MODE_COST = 12.0, MODE_DRAIN = 9.0}]], 0],
	["mode_other", MODES, "Чужая стихия в режиме", [
		["заметно хуже во всём", {MODE_WEAK = 0.55, MODE_NARROW = 0.7, MODE_SHORT = 0.55, MODE_SLOW = 0.7, MODE_DEAR = 1.2}],
		["слабее, как в 0.8", {MODE_WEAK = 0.7, MODE_NARROW = 0.75, MODE_SHORT = 0.65, MODE_SLOW = 1.0, MODE_DEAR = 1.0}],
		["как обычно", {MODE_WEAK = 1.0, MODE_NARROW = 1.0, MODE_SHORT = 1.0, MODE_SLOW = 1.0, MODE_DEAR = 1.0}]], 0],
	["mode_wind", MODES, "Ветер в режиме", [
		["сразу горит или морозит", {MODE_WIND = true}],
		["обычный", {MODE_WIND = false}]], 0],
	["deep_gale", MODES, "Ветер, когда включены и лёд, и холод вокруг", [
		["с осколками: медленнее, но больнее, оставляет наледь", {DEEP_GALE = true}],
		["как в одном ледяном режиме", {DEEP_GALE = false}]], 0],
	["mode_gale", MODES, "Ветер в режиме стоит", [
		["дороже, мана медленнее", {MODE_GALE = 1.25, MODE_GALE_LITTLE = 1.12, MODE_REGEN = 0.85}],
		["как чистый", {MODE_GALE = 1.0, MODE_GALE_LITTLE = 1.0, MODE_REGEN = 1.0}]], 0],
	["wind_rush", MODES, "Разгон чистого ветра", [
		["попадания подряд ускоряют", {RUSH = true}],
		["нет", {RUSH = false}]], 0],
	["rift_stops", MORE, "Рассечение обрывает луч и огнемёт", [
		["да", {RIFT_STOPS = true}],
		["нет", {RIFT_STOPS = false}]], 0],
	["mode_haste", MODES, "Своя стихия", [
		["быстрее на 25 %, дешевле на 20 %", {MODE_FAST = 1.25, MODE_CHEAP = 0.8}],
		["ещё быстрее и дешевле", {MODE_FAST = 1.45, MODE_CHEAP = 0.65}],
		["как обычно", {MODE_FAST = 1.0, MODE_CHEAP = 1.0}]], 0],
	["aura_helps", MODES, "Холод вокруг", [
		["помогает льду, мешает огню", {AURA_STRONG = 1.2, AURA_WEAK = 0.75, AURA_WIDE = 1.12, AURA_NARROW = 0.85, AURA_SHORT = 0.8, AURA_FAST = 1.12, AURA_SLOW = 0.85, AURA_CHEAP = 0.9, AURA_DEAR = 1.15}],
		["ни на что не влияет", {AURA_STRONG = 1.0, AURA_WEAK = 1.0, AURA_WIDE = 1.0, AURA_NARROW = 1.0, AURA_SHORT = 1.0, AURA_FAST = 1.0, AURA_SLOW = 1.0, AURA_CHEAP = 1.0, AURA_DEAR = 1.0}]], 0],
	["deep_ice", MODES, "Ледяной режим и холод вокруг вместе", [
		["своя большая прибавка: крупнее, дольше, больнее", {DEEP_OWN = true}],
		["просто перемножаются", {DEEP_OWN = false}]], 0],
	["ice_spares", MODES, "Холод и сам ледяной маг", [
		["свой не морозит, чужой хуже", {ICE_SPARES = true}],
		["морозит, как всех", {ICE_SPARES = false}]], 0],
	["mode_bolts", MODES, "Мана-снаряды в режиме", [
		["его цвета, чуть больнее", {MODE_BOLTS = true}],
		["обычные", {MODE_BOLTS = false}]], 0],
	["mode_own", MODES, "Своя стихия сильнее", [
		["в 1,3 раза", {MODE_STRONG = 1.3}],
		["в 1,5", {MODE_STRONG = 1.5}],
		["в 1,15", {MODE_STRONG = 1.15}]], 0],
	["sweep_pace", WIND, "Взмах", [
		["быстрее, крепче", {SWEEP_WINDUP = 0.24, SWEEP_TIME = 0.60, SWEEP_DAMAGE = 24.0, SWEEP_STEADY = 12.0}],
		["как было", {SWEEP_WINDUP = 0.32, SWEEP_TIME = 0.80, SWEEP_DAMAGE = 30.0, SWEEP_STEADY = 0.0}],
		["быстрый, слабый", {SWEEP_WINDUP = 0.16, SWEEP_TIME = 0.45, SWEEP_DAMAGE = 20.0, SWEEP_STEADY = 12.0}]], 0],
	["rift_look", WIND, "Рассечение выглядит", [
		["росчерк ветра", {RIFT_LOOK = 0}],
		["разрыв в воздухе", {RIFT_LOOK = 1}],
		["щель в земле", {RIFT_LOOK = 2}]], 0],
	["wave_pace", WIND, "Волна", [
		["быстрее, колонна её делит", {WAVE_WINDUP = 0.28, WAVE_RECOVER = 0.28, WAVE_ROUND = true}],
		["как было, колонна гасит", {WAVE_WINDUP = 0.32, WAVE_RECOVER = 0.40, WAVE_ROUND = false}]], 0],
	["wind_temper", WIND, "Порыв, взмах, рассечение", [
		["горят и леденеют", {WIND_TEMPER = true}],
		["как было", {WIND_TEMPER = false}]], 0],
	["kn_team", KNIGHTS, "В группе", [
		["действуют сообща", {KNIGHT_TEAM = true}],
		["как было", {KNIGHT_TEAM = false}]], 0],
	["kn_reads", KNIGHTS, "От заклинаний", [
		["уходят по замаху", {KNIGHT_READS = true}],
		["как было", {KNIGHT_READS = false}]], 0],
	["kn_hops", KNIGHTS, "Рыцарь с мечом и лучник", [
		["отскакивают раз в 5 с", {KNIGHT_HOPS = true}],
		["не умеют, как было", {KNIGHT_HOPS = false}]], 0],
	["sp_throw", KNIGHTS, "Сильный копейщик бросает копьё", [
		["при 5 % здоровья", {SPEAR_THROW_AT = 0.05}],
		["при 20 %", {SPEAR_THROW_AT = 0.20}],
		["никогда", {SPEAR_THROW_AT = 0.0}]], 0],
	["sp_turn", KNIGHTS, "Сильный копейщик на разбеге", [
		["чуть доворачивает", {LANCE_TURN = 0.85}],
		["сильно", {LANCE_TURN = 1.6}],
		["только прямо", {LANCE_TURN = 0.0}]], 0],
	["mk_heavy", KNIGHTS, "Тяжёлых стрел у сильного", [
		["каждая 4-я", {MARKSMAN_EVERY = 4}],
		["каждая 2-я", {MARKSMAN_EVERY = 2}],
		["каждая 7-я", {MARKSMAN_EVERY = 7}]], 0],
	["mk_takes", KNIGHTS, "Тяжёлая стрела в огне и льду", [
		["берёт стихию", {CHARGED_TAKES = true}],
		["остаётся прежней", {CHARGED_TAKES = false}]], 0],
	["hm_hp", KNIGHTS, "Снарядов на молотобойца", [
		["15", {HAMMER_HP = 135.0}],
		["11", {HAMMER_HP = 99.0}],
		["20", {HAMMER_HP = 180.0}]], 0],
	["hm_wave", KNIGHTS, "Волна от молота", [
		["3 м", {QUAKE_RADIUS = 3.0}],
		["2,4 м", {QUAKE_RADIUS = 2.4}],
		["3,8 м", {QUAKE_RADIUS = 3.8}]], 0],
	["hm_swat", KNIGHTS, "Молот гасит", [
		["слабые заклинания", {HAMMER_MIGHT = 0.6}],
		["почти любые", {HAMMER_MIGHT = 1.0}],
		["ничего", {HAMMER_MIGHT = 0.0}]], 0],
	["th_rest", KNIGHTS, "Вор после двух рывков ждёт", [
		["3 с", {THIEF_REST = 3.0}],
		["2 с", {THIEF_REST = 2.0}],
		["5 с", {THIEF_REST = 5.0}]], 0],
	["th_smoke", KNIGHTS, "Сильный вор в дыму", [
		["4,5 с", {SMOKE_TIME = 4.5}],
		["7 с", {SMOKE_TIME = 7.0}],
		["не прячется", {SMOKE_TIME = 0.0}]], 0],
	["th_poison", KNIGHTS, "Яд на кинжале", [
		["8 здоровья за 4 с", {POISON_DPS = 2.0}],
		["16 здоровья", {POISON_DPS = 4.0}],
		["нет", {POISON_DPS = 0.0}]], 0],
	["gb_hp", KNIGHTS, "Мана-снарядов на гоблина", [
		["2", {GOBLIN_HP = 18.0}],
		["1", {GOBLIN_HP = 9.0}],
		["3", {GOBLIN_HP = 27.0}]], 0],
	["gb_leap", KNIGHTS, "Гоблин прыгает", [
		["иногда", {GOBLIN_LEAPS = 2.0}],
		["часто", {GOBLIN_LEAPS = 0.7}],
		["никогда", {GOBLIN_LEAPS = 9999.0}]], 0],
	["gb_hop", KNIGHTS, "Гоблин отскакивает", [
		["раз в 2,4 с", {GOBLIN_HOP_EVERY = 2.4}],
		["раз в 5 с", {GOBLIN_HOP_EVERY = 5.0}],
		["не умеет", {GOBLIN_HOP_EVERY = 999.0}]], 0],
	["gd_hp", KNIGHTS, "Мана-снарядов на гоблина с луком и с кинжалом", [
		["4", {BIG_GOBLIN_HP = 36.0}],
		["3", {BIG_GOBLIN_HP = 27.0}],
		["6", {BIG_GOBLIN_HP = 54.0}]], 0],
	["sh_slow", KNIGHTS, "Шаман колдует дольше мага", [
		["в 1,7 раза", {SHAMAN_SLOW = 1.7}],
		["в 2,2 раза", {SHAMAN_SLOW = 2.2}],
		["как маг", {SHAMAN_SLOW = 1.0}]], 0],
	["sh_guard", KNIGHTS, "Сколько гоблинов прикрывают шамана", [
		["половина, до 4", {SHAMAN_GUARDS = 4}],
		["двое", {SHAMAN_GUARDS = 2}]], 0],
	["sh_heal", KNIGHTS, "Шаман лечит гоблинов вокруг", [
		["по 20 здоровья", {SHAMAN_HEAL = 20.0}],
		["по 35", {SHAMAN_HEAL = 35.0}],
		["не лечит", {SHAMAN_HEAL = 0.0}]], 0],
	["sh_often", KNIGHTS, "Как часто шаман лечит и злит", [
		["редко", {SHAMAN_HELPS = 5, SHAMAN_HELP_REST = 1.0}],
		["ещё реже", {SHAMAN_HELPS = 8, SHAMAN_HELP_REST = 1.6}],
		["часто", {SHAMAN_HELPS = 2, SHAMAN_HELP_REST = 0.4}]], 0],
	["sh_rage", KNIGHTS, "Гоблины в ярости от шамана", [
		["8 с", {RAGE_TIME = 8.0}],
		["14 с", {RAGE_TIME = 14.0}],
		["не умеет", {RAGE_TIME = 0.0}]], 0],
	["hb_hp", KNIGHTS, "Мана-снарядов на хобгоблина", [
		["10", {HOB_HP = 90.0}],
		["7", {HOB_HP = 63.0}],
		["14", {HOB_HP = 126.0}]], 0],
	["hb_spin", KNIGHTS, "Хобгоблин крутится", [
		["иногда", {HOB_SPINS = 0.28}],
		["часто", {HOB_SPINS = 0.55}],
		["никогда", {HOB_SPINS = 0.0}]], 0],
	["oc_hp", KNIGHTS, "Мана-снарядов на орка", [
		["18", {ORC_HP = 162.0}],
		["14", {ORC_HP = 126.0}],
		["24", {ORC_HP = 216.0}]], 0],
	["oc_poise", KNIGHTS, "Орка сбивает с ног", [
		["сильный удар и ещё немного", {ORC_POISE = 75.0}],
		["один сильный", {ORC_POISE = 40.0}],
		["почти ничего", {ORC_POISE = 130.0}]], 0],
	["oc_cuts", KNIGHTS, "Орк режет воздух", [
		["раз в 6 с", {ORC_CUTS_EVERY = 6.0}],
		["раз в 3,5 с", {ORC_CUTS_EVERY = 3.5}],
		["никогда", {ORC_CUTS_EVERY = 0.0}]], 0],
	["st_shield", STYLE, "Идеальный щит", [
		["0,15 с", {PERFECT_SHIELD = 0.15}],
		["0,1 с, трудно", {PERFECT_SHIELD = 0.10}],
		["0,25 с, легко", {PERFECT_SHIELD = 0.25}],
		["выключен", {PERFECT_SHIELD = 0.0}]], 0],
	["st_back", STYLE, "Снаряд в идеальный щит", [
		["летит назад", {PERFECT_RETURNS = true}],
		["гаснет", {PERFECT_RETURNS = false}]], 0],
	["st_mana", STYLE, "Мана за точность", [
		["немного", {PERFECT_MANA = 8.0, DODGE_MANA = 5.0}],
		["побольше", {PERFECT_MANA = 16.0, DODGE_MANA = 10.0}],
		["нет", {PERFECT_MANA = 0.0, DODGE_MANA = 0.0}]], 0],
	["st_dodge", STYLE, "Идеальный рывок", [
		["0,15 с", {PERFECT_DODGE = 0.15}],
		["0,1 с, трудно", {PERFECT_DODGE = 0.10}],
		["0,25 с, легко", {PERFECT_DODGE = 0.25}],
		["выключен", {PERFECT_DODGE = 0.0}]], 0],
	["st_gives", STYLE, "Рывок вовремя даёт", [
		["всё сразу", {DODGE_DASH = 1.0, DODGE_RUSH = 1.3}],
		["заряд", {DODGE_DASH = 1.0, DODGE_RUSH = 1.0}],
		["скорость", {DODGE_DASH = 0.0, DODGE_RUSH = 1.3}],
		["ничего", {DODGE_DASH = 0.0, DODGE_RUSH = 1.0}]], 0],
	["st_slow", STYLE, "Замедление времени", [
		["среднее", {SLOW_MO = 1.0}],
		["долгое", {SLOW_MO = 1.7}],
		["выключено", {SLOW_MO = 0.0}]], 0],
	["st_big", STYLE, "Мощные моменты", [
		["замедляются", {BIG_MOMENTS = true}],
		["как было", {BIG_MOMENTS = false}]], 0],
	["st_full", STYLE, "Попал полным зарядом", [
		["микростоп", {FULL_STOP = 0.09}],
		["подольше", {FULL_STOP = 0.14}],
		["как было", {FULL_STOP = 0.0}]], 0],
	["st_blast", STYLE, "Взрывы", [
		["таймстоп", {BLAST_STOP = 1.0}],
		["подольше", {BLAST_STOP = 1.7}],
		["как было", {BLAST_STOP = 0.0}]], 0],
	["st_break", STYLE, "Сломан щит", [
		["стоп и замедление", {BREAK_STOP = 0.09, BREAK_SLOW = 1.0}],
		["только стоп", {BREAK_STOP = 0.09, BREAK_SLOW = 0.0}],
		["как было", {BREAK_STOP = 0.0, BREAK_SLOW = 0.0}]], 0],
	["st_stops", STYLE, "Стоп-кадры от ударов", [
		["вдвое короче", {HIT_STOPS = 0.5}],
		["как было", {HIT_STOPS = 1.0}],
		["нет", {HIT_STOPS = 0.0}]], 0],
	["gear", STYLE, "Вещи героя", [
		["помогают в бою", {GEAR = true}],
		["только для вида, как было", {GEAR = false}]], 0],
	["st_hush", STYLE, "Звук при замедлении", [
		["глохнет", {HUSH = true}],
		["обычный", {HUSH = false}]], 0],
]
## Эти разделы на своих страницах, а не в общих «Правилах боя».
const APART := [PHYSICS, WIND, FOES, KNIGHTS, ICE, MODES, MORE, STYLE]

enum { ID, GROUP, TITLE, VARIANTS, ADVICE, HINT }     ## HINT есть только у физики: что это значит

const EDITION := 5                    ## растёт, когда меняются «Новые»: тогда игра один раз включает их сама

static var chosen := {}               ## id строки: номер варианта
static var mine := {}                 ## последний набор, собранный руками

static func _static_init() -> void:
	use("new")

static func groups() -> Array[String]:
	var out: Array[String] = []
	for r in TABLE: if not out.has(r[GROUP]): out.append(r[GROUP])
	return out

static func pick(id: String, i: int) -> void:
	chosen[id] = i
	mine = chosen.duplicate()
	apply()

## Готовый набор: "old" как было, "new" что предлагаю, "mine" собранный руками.
static func use(kind: String) -> void:
	for r in TABLE:
		match kind:
			"old": chosen[r[ID]] = 0
			"new": chosen[r[ID]] = r[ADVICE]
	if kind == "mine": load_set(mine)
	else: apply()

## Набор из файла настроек. Незнакомые строки пропускаем, новых в файле может не быть: для них берём предлагаемое.
static func load_set(from: Dictionary) -> void:
	for r in TABLE: chosen[r[ID]] = clampi(int(from.get(r[ID], r[ADVICE])), 0, (r[VARIANTS] as Array).size() - 1)
	apply()

## Каким набором сейчас играем.
static func current() -> String:
	if TABLE.all(func(r: Array) -> bool: return chosen[r[ID]] == 0): return "old"
	if TABLE.all(func(r: Array) -> bool: return chosen[r[ID]] == r[ADVICE]): return "new"
	return "mine"

static func apply() -> void:
	var b: GDScript = load("res://scripts/core/balance.gd")
	for r in TABLE:
		var numbers: Dictionary = r[VARIANTS][chosen[r[ID]]][1]
		for k: String in numbers:
			var v: Variant = numbers[k]
			if v is Array: v = Array(v as Array, TYPE_FLOAT, "", null)
			b.set(k, v)

## Набор словами: для файла рядом с игрой.
static func text() -> String:
	var out := ""
	var last := ""
	for r in TABLE:
		if r[GROUP] != last: last = r[GROUP]; out += "\n%s\n" % last
		var i: int = chosen[r[ID]]
		out += "  %s: %s%s\n" % [r[TITLE], r[VARIANTS][i][0], " (как было)" if i == 0 and not r[GROUP] in APART else ""]
	return out.strip_edges()

## Коротко: номера вариантов по порядку строк, 1 это как было.
static func code() -> String:
	var out := ""
	for r in TABLE: out += str(chosen[r[ID]] + 1)
	return out
