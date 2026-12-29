class_name StoneGoblinBrain
extends ArcherBrain
## Голова гоблина с камнями: держится далеко, как лучник, от подбежавшего удирает и сразу кидает снова.

func _shot() -> Knight.Act: return Knight.Act.STONE
func _loose(it: Intent, _a: Knight.Act) -> void: it.stone = true
func _nimble() -> bool: return true
## Огня камень не боится, мешает только стена.
func _sees() -> bool: return not Combat.wall_between(me, me.chest(), foe.chest())
