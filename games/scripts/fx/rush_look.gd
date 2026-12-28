class_name RushLook
extends Node3D
## Вид разгона: у ног кружат серпики ветра, по одному за каждое попадание подряд. Чем больше их, тем быстрее кружат.

var mage: Mage
var _arcs: Array[MeshInstance3D] = []
var _k := PackedFloat32Array()
var _turn := 0.0

func _ready() -> void:
	mage = (get_parent() as MageVisual).mage
	if mage == null: set_process(false); return
	mage.rushed.connect(_on)

func _build() -> void:
	var m := Fx.mat(Fx.SH_BLADE, {color = Fx.wind_of(mage), energy = 2.0})
	for i in Balance.RUSH_MOST:
		var n := MeshInstance3D.new()
		n.mesh = Fx.shared("crescent", Fx._crescent) as Mesh
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)
		_arcs.append(n)
		_k.append(0.0)

func _on(n: int) -> void:
	if _arcs.is_empty(): _build()
	set_process(true)
	if n == 0: return
	var at := mage.global_position + Vector3.UP * 0.1
	Fx.ring(at, 0.8 + 0.12 * n, Fx.wind_of(mage), 0.25, 1.6)
	Sfx.play("gust", mage.chest(), -14.0 + n, 1.25 + 0.12 * n)

func _process(dt: float) -> void:
	var some := false
	_turn += dt * (3.0 + mage.rush * 1.1)
	for i in _arcs.size():
		_k[i] = move_toward(_k[i], 1.0 if i < mage.rush else 0.0, dt * 5.0)
		_arcs[i].visible = _k[i] > 0.01
		if not _arcs[i].visible: continue
		some = true
		var a := _turn + TAU * i / _arcs.size()
		_arcs[i].position = Vector3(cos(a) * 0.62, 0.18 + 0.10 * i, sin(a) * 0.62)
		_arcs[i].basis = Basis(Vector3.UP, -a - PI * 0.5 + PI) * Basis.from_scale(Vector3(0.40, 0.34, 0.24) * _k[i])
	if not some and mage.rush == 0: set_process(false)
