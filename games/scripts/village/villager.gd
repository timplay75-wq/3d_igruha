class_name Villager
extends Node3D
## Мирный житель: стоит на месте, поворачивается к герою, когда тот рядом. Не боец, поэтому задеть его нельзя.
## Кто он и что говорит, написано в Talks.

const SH_BODY := preload("res://assets/shaders/mage.gdshader")
const TURNS_AT := 5.0                 ## ближе этого замечает героя

var id := ""
var reach := 2.4                      ## с какого расстояния с ним можно говорить
var home := 0.0                       ## куда смотрит, когда рядом никого
var greets := "hello"                ## с какой реплики начинает
var says := ""                        ## кричит: слова видны над головой
var _anim: AnimationPlayer
var guest: Node3D                     ## герой
var title: String:
	get: return Talks.PEOPLE[id].title

func _ready() -> void:
	rotation.y = home
	if DisplayServer.get_name() == "headless": return
	var q: Dictionary = Talks.PEOPLE[id]
	var body := (load("res://assets/models/%s.glb" % q.model) as PackedScene).instantiate()
	add_child(body)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.visible = m.name == &"MageMesh" or str(m.name) in q.get("shows", [])
		m.material_override = Fx.mat(SH_BODY, {tint = q.hat if m.name == &"Hat" and q.has("hat") else q.tint, energy = 0.4})
		m.extra_cull_margin = 1.0
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var anim := _anim
	anim.get_animation("Idle_Neutral").loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle_Neutral")
	anim.seek(fmod(position.x * 1.7 + 20.0, 2.0))                     # чтобы не дышали в такт

func _process(dt: float) -> void:
	var want := home
	if guest and is_instance_valid(guest):
		var to := guest.global_position - global_position
		if Vector2(to.x, to.z).length() < TURNS_AT: want = atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-5.0 * dt))

## Съёжился от удара рядом.
func cower() -> void:
	if _anim == null: return
	_anim.play("HitRecieve", 0.08, 0.8)
	_anim.queue("Idle_Neutral")

func head() -> Vector3: return global_position + Vector3.UP * 2.15
