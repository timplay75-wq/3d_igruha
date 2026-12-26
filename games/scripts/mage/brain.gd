class_name Brain
extends Node
## Тот, кто управляет бойцом: игрок или ИИ.

var body: Fighter
var mage: Mage                        ## он же, если это маг

func take(who: Fighter) -> void:
	body = who
	mage = who as Mage

func think(_intent: Intent, _dt: float) -> void:
	pass
