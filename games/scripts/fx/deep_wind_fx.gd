class_name DeepWindFx
extends Node3D
## Осколки льда внутри ветра при двойном льде. В сверле они кружат спиралью и крутятся вместе с ним, в разрезе и волне летят впереди дуги.

var shot: Projectile
var _bits: Array[MeshInstance3D] = []
var _t := 0.0

static func dress(p: Projectile) -> DeepWindFx:
	var n := DeepWindFx.new()
	n.shot = p
	n.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(n)
	return n

func _ready() -> void:
	var mt := IceFx.ice_shared(IceFx.of(shot.source as Mage), 1.7)
	for i: int in {Projectile.Kind.BLADE: 5, Projectile.Kind.WAVE: 9, Projectile.Kind.DRILL: 9}[shot.kind]:
		var b := MeshInstance3D.new()
		b.mesh = IceShotsFx.spike(i)
		b.material_override = mt
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_bits.append(b)
	_process(0.0)

func _process(dt: float) -> void:
	_t += dt
	var n := _bits.size()
	for i in n:
		var b := _bits[i]
		if shot.kind == Projectile.Kind.DRILL:
			# спираль: у острия узкая, к хвосту шире
			var back := float(i) / n
			var a := _t * 16.0 + i * 2.4
			var r := lerpf(0.10, 0.62, back)
			b.position = Vector3(cos(a) * r, sin(a) * r, lerpf(-0.75, 1.15, back))
			b.basis = Basis(Vector3.BACK, a) * Basis(Vector3.UP, 0.35 * back) * Basis.from_scale(Vector3.ONE * lerpf(0.85, 0.55, back))
		else:
			var x := 2.0 * (i + 0.5) / n - 1.0
			b.position = Vector3(x * shot.radius * 0.92, 0.10 * sin(_t * 9.0 + i * 1.9), 0.55 * x * x * shot.radius - 0.35)
			b.basis = Basis(Vector3.UP, -x * 0.55) * Basis(Vector3.BACK, _t * 7.0 + i) * Basis.from_scale(Vector3.ONE * (0.75 if i % 2 == 0 else 0.55))
