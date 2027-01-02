class_name Siege
extends Node
## Бой на карте со стражей (Place.posted). Вступления нет: герой сразу идёт от костра. Погиб: через пару секунд снова у костра,
## и все враги на местах. Победа: последний враг упал и знамя стало его. На обычной арене ничего не делает.

const BACK := 2.6                     ## столько от смерти до новой попытки
const DARK := 0.35                    ## и столько темнеет перед ней

var duel: Duel
var garrison := Garrison.new()
var trophy := Trophy.new()
var marks := GuardMarks.new()
var on := false                       ## сейчас бой на такой карте
var _dark := 0.0
var _dark_want := 0.0

func setup(d: Duel, screen: Node, under: Node) -> void:
	duel = d
	add_child(garrison)
	add_child(trophy)
	marks.setup(garrison, trophy, d.camera, d.hero)
	screen.add_child(marks)
	screen.move_child(marks, under.get_index())
	trophy.taken.connect(_mine)
	d.hero.died.connect(func(_h: Hit) -> void: if on and duel.state == Duel.State.WON: fell())   # свой же взрыв, когда всё уже взято
	garrison.alarmed.connect(func(_who: Fighter) -> void: duel.said.emit("Тревога", "Теперь знают все", 1.6); Sfx.music(1.0))
	garrison.noticed.connect(func(_who: Fighter) -> void: Sfx.music(1.0))
	garrison.gave_up.connect(func() -> void: duel.said.emit("Стража отстала", "На постах они залечат раны", 2.6))
	garrison.calmed.connect(func() -> void: Sfx.music(0.45))

## Все расставлены: дальше за врагов до боя решает стража.
func begin() -> void:
	trophy.close()
	on = Place.now.posted
	marks.visible = on
	if on: garrison.post(duel.hero, duel.enemies(), duel.squad, _free())
	else: garrison.stop()

## На тренировке стража стоит на постах только в режиме «дерутся», иначе все делают, что велено.
func _free() -> bool: return duel.training and duel.drill != AIBrain.Drill.FIGHT

func hello() -> void: duel.said.emit(Place.now.title, "Войди в ворота. Заметит один: есть две секунды, потом узнают все", 4.5)

## Герой погиб: темнеет, и он снова у костра. true: дуэль сама ничего показывать не должна.
func fell() -> void:
	duel.said.emit("Ты погиб", "", BACK)
	await get_tree().create_timer(BACK - DARK, false).timeout
	if not on or duel.hero.alive(): return
	_dark_want = 1.0
	await get_tree().create_timer(DARK, false).timeout
	_dark_want = 0.0
	if on and not duel.hero.alive(): duel.again()

## Последний враг упал.
func cleared() -> void:
	duel.hero.burn_left = 0.0
	trophy.open(duel.hero)
	duel.said.emit("Врагов больше нет", "Подойди к знамени", 4.0)

func _mine() -> void:
	if not on: return                                                   # на общей карте это дело шаек (Bands)
	duel.captured()
	duel.said.emit(Place.now.title + " твой", "У синего огня вернутся здоровье, мана и зелья", 6.0)
	marks.hint = "Enter: напасть ещё раз     Esc: меню"

func _process(dt: float) -> void:
	_dark = move_toward(_dark, _dark_want, dt / DARK)
	marks.dark = _dark
	if on and _free() and not garrison.awake: garrison.wake()
	if on and trophy.step != Trophy.Step.TAKEN: marks.hint = ""
