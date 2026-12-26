class_name Arena
extends Node3D
## Двор с колоннами. Модель и коллайдеры приходят из arena.glb (tools/build_arena.py),
## здесь только материал, огонь в жаровнях и преграды для частиц огня.

const SH_STONE := preload("res://assets/shaders/stone.gdshader")

var covers: Array[Vector3] = []
var _fires: Array[OmniLight3D] = []
var _t := 0.0

func _ready() -> void:
	covers = covers_of(self)
	if DisplayServer.get_name() == "headless": return
	var m := Fx.mat(SH_STONE)
	for i in find_children("*", "MeshInstance3D", true, false): (i as MeshInstance3D).material_override = m
	for f in find_children("Fire_*", "Node3D", true, false): _brazier(f as Node3D)
	_particle_walls()

func _brazier(at: Node3D) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0.2, 1.4, 0)
	pm.scale_min = 0.40
	pm.scale_max = 0.85
	pm.angle_min = -30.0
	pm.angle_max = 30.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.scale_curve = Fx.curve([Vector2(0, 0.7), Vector2(0.25, 1), Vector2(1, 0.25)])
	var p := Fx.particles(22, 0.7, Fx.quad(Vector2.ONE), Fx.fire_mat(1.4, 0.15), pm)
	p.position.y = 0.12
	p.preprocess = 1.0
	at.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.light_energy = 3.0
	l.omni_range = 7.5
	l.shadow_enabled = true
	l.position.y = 0.6
	at.add_child(l)
	_fires.append(l)

func _process(dt: float) -> void:
	_t += dt
	for i in _fires.size():
		_fires[i].light_energy = 3.0 + 0.5 * sin(_t * 9.0 + i * 2.1) + 0.35 * sin(_t * 17.3 + i) + 0.2 * sin(_t * 31.0 + i * 0.7)

## Огонь огнемёта разбивается о колонны и стены.
func _particle_walls() -> void:
	for c in covers:
		var b := GPUParticlesCollisionBox3D.new()
		b.size = Vector3(c.y * 1.75, 5.0, c.y * 1.75)
		b.position = Vector3(c.x, 2.5, c.z)
		add_child(b)
	var n := 16
	for i in n:
		var a := TAU * i / n
		var b := GPUParticlesCollisionBox3D.new()
		b.size = Vector3(6.2, 6.0, 2.0)
		b.position = Vector3(sin(a), 0, cos(a)) * (Combat.ARENA_RADIUS + 1.55) + Vector3.UP * 3.0
		b.rotation.y = a
		add_child(b)
	var floor_box := GPUParticlesCollisionBox3D.new()
	floor_box.size = Vector3(34, 1, 34)
	floor_box.position.y = -0.5
	add_child(floor_box)

## Колонны как круги укрытия: x, z центр, y радиус. Берём прямо из коллайдеров, чтобы не дублировать числа.
static func covers_of(root: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b in root.find_children("Pillar*", "StaticBody3D", true, false):
		for s in b.find_children("*", "CollisionShape3D", true, false):
			var shape := (s as CollisionShape3D).shape as ConvexPolygonShape3D
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for p in shape.points:
				var q: Vector3 = (s as CollisionShape3D).global_transform * p
				lo = lo.min(q); hi = hi.max(q)
			var c := (lo + hi) * 0.5
			out.append(Vector3(c.x, (hi.x - lo.x) * 0.5, c.z))
	return out
