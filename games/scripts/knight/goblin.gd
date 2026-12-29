class_name Goblin
extends Knight
## Гоблин с дубинкой. Ниже всех, быстрый и очень слабый: падает с двух мана-снарядов.
## Бьёт наотмашь сбоку, а издалека прыгает и бьёт сильнее. Любой его удар сбивает каст, но мана-щит не ломает ни один.
## Уходит от снарядов короткими отскоками. Раненый не отступает: так решил игрок.

var seated := 0.0                     ## 1 сидит у костра, 0 стоит

func sort() -> String: return "goblin"

func _measure() -> void:
	super()
	hp_max = Balance.GOBLIN_HP
	swift *= Balance.GOBLIN_SWIFT
	heft = Balance.GOBLIN_HEFT
	hard_share = 0.0
	lunge_rest = Balance.GOBLIN_LEAPS
	hop_every = Balance.GOBLIN_HOP_EVERY
	hop_far = Balance.GOBLIN_HOP_FAR
	hop_time = Balance.GOBLIN_HOP_TIME
	wits = 0.35

func tall() -> float: return Balance.GOBLIN_TALL
func hit_radius() -> float: return Balance.GOBLIN_RADIUS
func hard_blow() -> Act: return Act.SWING
func can_hop() -> bool: return hop_every < 100.0 and hop_in <= 0.0 and bound_left <= 0.0 and act == Act.NONE

## В воздухе ли он: 0 только оторвался, 1 приземлился. Меньше нуля: стоит на земле.
func flight() -> float:
	if act != Act.LUNGE or not _fell or act_time >= _blow.windup + _blow.lasts: return -1.0
	return (act_time - _blow.windup) / _blow.lasts
