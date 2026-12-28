class_name Archer
extends Knight
## Лучник. Держится далеко, около секунды целится, и всё это время видно, куда полетит стрела. Любое попадание сбивает выстрел.
## Здоровья меньше, чем у рыцаря, меча нет. Когда и куда бежать, решает ArcherBrain.

signal loosed(p: Arrow)

func sort() -> String: return "archer"

func _measure() -> void:
	super()
	hp_max = Balance.ARCHER_HP
	swift *= Balance.ARCHER_SWIFT

func hard_blow() -> Act: return Act.SHOT

func _strike() -> void:
	var was := _fell
	super()
	if aiming() and _fell and not was: _loose()

func _loose() -> void: loosed.emit(Arrow.loose(self, _blow))
