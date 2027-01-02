class_name Trophy
extends Node3D
## После победы: подойди к знамени, оно станет твоим, и рядом загорится место отдыха. Есть только на картах, где задано, где это.

signal taken

const REACH := 2.7                    ## ближе этого знамя меняет хозяина
const TAKES := 1.6                    ## за столько секунд
const WARM := 2.0                     ## радиус места отдыха
const HEALS := 35.0                   ## здоровья в секунду
const FILLS := 45.0                   ## маны в секунду
const BREWS := 1.2                    ## столько секунд на одно зелье
const SH_FIRE := preload("res://assets/shaders/fire_sprite.gdshader")
const BLUE := Color(0.24, 0.60, 1.0)

enum Step { NONE, WAITS, TAKEN }

var step := Step.NONE
var done := 0.0                       ## насколько знамя уже моё
var hero: Mage
var near := false                     ## герой у знамени
var resting := false                  ## герой отдыхает
var _brew := 0.0
var _rune: MeshInstance3D
var _rune_mat: ShaderMaterial
var _light: OmniLight3D
var _t := 0.0

## Врагов не осталось: знамя ждёт.
func open(who: Mage) -> void:
	close()
	hero = who
	if Place.now.banner_at == Vector3.INF: return
	step = Step.WAITS
	if DisplayServer.get_name() == "headless": return
	_mark(Place.now.banner_at, REACH * 0.8)

## Знамя взято раньше: место отдыха уже горит.
func keep(who: Mage) -> void:
	close()
	hero = who
	step = Step.TAKEN
	Place.now.paint(1.0)
	if DisplayServer.get_name() != "headless": _rest()

## Новый бой: знамя снова чужое.
func close() -> void:
	step = Step.NONE
	done = 0.0
	near = false
	resting = false
	for c in get_children(): c.queue_free()
	_rune = null
	_light = null
	if Place.now: Place.now.paint(0.0)

func _physics_process(dt: float) -> void:
	if step == Step.NONE or not hero.alive(): return
	var at := Place.flat(hero.global_position)
	if step == Step.WAITS:
		near = at.distance_to(Place.now.banner_at) < REACH
		done = clampf(done + (dt if near else -dt * 0.6) / TAKES, 0.0, 1.0)
		Place.now.paint(done)
		if done >= 1.0: _take()
		return
	var was := resting
	resting = at.distance_to(Place.now.rest_at) < WARM
	if not resting: _brew = 0.0; return
	if not was: Sfx.play("rest", Place.now.rest_at + Vector3.UP)
	hero.burn_left = 0.0
	hero.hp = minf(hero.hp_max, hero.hp + HEALS * dt)
	hero.gain(FILLS * dt)
	if hero.potions >= hero.potions_max: return
	_brew += dt
	if _brew >= BREWS: _brew = 0.0; hero.potions += 1; hero.healed.emit(0.0)

func _take() -> void:
	step = Step.TAKEN
	near = false
	taken.emit()
	Sfx.flat("banner")
	if DisplayServer.get_name() == "headless": return
	for c in get_children(): c.queue_free()
	var at := Place.now.banner_at
	Fx.ring(at, 5.5, BLUE, 0.9, 2.6)
	Fx.light(at + Vector3.UP * 2.0, BLUE, 7.0, 10.0, 1.4)
	Fx.sparks(at + Vector3.UP * 0.4, Vector3.UP, BLUE, 44, 9.0, 34.0, 1.2, 1.1, 4.0)
	_rest()

# ------------------------------------------------------------ вид
## Круг на полу: заливка показывает, сколько осталось.
func _mark(at: Vector3, r: float) -> void:
	_rune = MeshInstance3D.new()
	_rune.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	_rune.scale = Vector3(r, 1, r)
	_rune_mat = Fx.mat(Fx.SH_RUNE, {color = Color(0.05, 0.52, 1.0), flare = Vector3(0.08, 0.60, 1.0), fill = 0.0, alpha = 0.0, energy = 0.9})
	_rune.material_override = _rune_mat
	_rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rune)
	_rune.position = at + Vector3.UP * 0.045
	_light = OmniLight3D.new()
	_light.light_color = BLUE
	_light.omni_range = r * 2.6
	add_child(_light)
	_light.position = at + Vector3.UP * 1.1

## Синий огонь на полу и круг, внутри которого отдыхают.
func _rest() -> void:
	var at := Place.now.rest_at
	_mark(at, WARM)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 1.3, 0)
	pm.scale_min = 0.40
	pm.scale_max = 0.85
	pm.angle_min = -30.0
	pm.angle_max = 30.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.scale_curve = Fx.curve([Vector2(0, 0.7), Vector2(0.25, 1), Vector2(1, 0.25)])
	var fire := Fx.particles(22, 0.7, Fx.quad(Vector2.ONE), Fx.mat(SH_FIRE, {energy = 1.3, smoke = 0.0, hot = Color(0.80, 0.95, 1.0), mid = Color(0.16, 0.50, 1.0), cool = Color(0.02, 0.08, 0.45)}), pm)
	fire.position = at + Vector3.UP * 0.15
	add_child(fire)
	var up := ParticleProcessMaterial.new()
	up.direction = Vector3.UP
	up.spread = 4.0
	up.initial_velocity_min = 0.5
	up.initial_velocity_max = 1.2
	up.gravity = Vector3.ZERO
	up.scale_min = 0.25
	up.scale_max = 0.55
	up.particle_flag_align_y = true
	up.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	up.emission_ring_axis = Vector3.UP
	up.emission_ring_radius = WARM * 0.92
	up.emission_ring_inner_radius = 0.3
	up.emission_ring_height = 0.0
	var dust := Fx.particles(26, 1.5, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(BLUE, 4.0), up)
	dust.position = at + Vector3.UP * 0.1
	add_child(dust)

func _process(dt: float) -> void:
	if _rune == null: return
	_t += dt
	var k := 1.0 - exp(-6.0 * dt)
	var on := near if step == Step.WAITS else resting
	var was: float = _rune_mat.get_shader_parameter("alpha")
	_rune_mat.set_shader_parameter("alpha", lerpf(was, (1.0 if on else 0.65) if step == Step.WAITS else (0.75 if on else 0.4), k))
	_rune_mat.set_shader_parameter("fill", done if step == Step.WAITS else 0.35 + 0.1 * sin(_t * 2.0))
	_light.light_energy = lerpf(_light.light_energy, (1.6 if on else 1.0) + 0.25 * sin(_t * 3.1) + (1.0 * done if step == Step.WAITS else 1.2), k)
