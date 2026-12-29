class_name TreeCanvas
extends Control
## Поле древа: рисует ячейки и цепи, слушает мышь. Меняет только SkillTree, о правках сообщает странице.

signal picked                         ## выбрали другое
signal edited                         ## дерево поменялось
signal pointed(id: int)               ## мышь над другой ячейкой, 0 мимо всех
signal tapped(id: int)                ## щёлкнули по ячейке готового древа

const NEAR := 0.3
const FAR := 2.0
const SH_ROOT := preload("res://assets/shaders/mana_root.gdshader")
const ROOT_FIELD := 1.5               ## во сколько раз картинка начала шире его круга: языки выходят за край
const SIDES: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const PLUS := 13.0                    ## радиус плюсика на экране
const NAME_WIDTH := 150.0

enum Drag { NONE, PAN, MOVE, LINK, BOX }

var tree: SkillTree
var trying := false                   ## проба: щелчок берёт ячейку, а не выбирает
var ready_made := false               ## готовое древо: переставлять нельзя, что делать со щелчком, решает страница
var chosen: Array[int] = []           ## выбранные ячейки
var chain := Vector2i.ZERO            ## выбранная цепь
var pan := Vector2.ZERO
var zoom := 1.0

var _drag := Drag.NONE
var _from := Vector2.ZERO             ## где нажали, на экране
var _moved := false
var _hand := 0                        ## за какую ячейку тащим или из какой тянем цепь
var _side := Vector2.ZERO             ## за какой плюсик взялись
var _start := {}                      ## где стояли ячейки до перетаскивания
var _over := 0
var _halo: GradientTexture2D
var _icons := {}
var _roots := {}                      ## id: живая картинка начала

func _ready() -> void:
	clip_contents = true
	var ground := ColorRect.new()                                     # фон и начала лежат под всем, что рисует само поле
	ground.color = Color(0.028, 0.036, 0.055)
	ground.show_behind_parent = true
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ground)
	focus_mode = Control.FOCUS_CLICK
	mouse_exited.connect(func() -> void: _hover(0))
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	_halo = GradientTexture2D.new()
	_halo.gradient = g
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.width = 128
	_halo.height = 128

func to_screen(p: Vector2) -> Vector2: return p * zoom + pan
func to_field(p: Vector2) -> Vector2: return (p - pan) / zoom
func radius(id: int) -> float: return SkillTree.RADIUS[tree.cells[id].kind]

# ================================================================ выбор и вид
func choose(ids: Array[int]) -> void:
	chosen = ids
	chain = Vector2i.ZERO
	queue_redraw()
	picked.emit()

func choose_chain(l: Vector2i) -> void:
	chosen = []
	chain = l
	queue_redraw()
	picked.emit()

## После отмены и удаления выбранного может уже не быть.
func check() -> void:
	var left: Array[int] = chosen.filter(func(id: int) -> bool: return tree.cells.has(id))
	if not tree.cells.has(_over): _hover(0)
	_drag = Drag.NONE
	if left.size() != chosen.size() or not tree.links.has(chain) and chain != Vector2i.ZERO: choose(left)
	queue_redraw()

## Показать дерево целиком.
func fit() -> void:
	zoom = 1.0
	pan = size * 0.5
	if not tree.cells.is_empty():
		var r := Rect2(tree.cells.values()[0].at, Vector2.ZERO)
		for id in tree.cells: r = r.expand(tree.cells[id].at)
		r = r.grow(130.0)
		zoom = clampf(minf(size.x / r.size.x, size.y / r.size.y), NEAR, 1.2)
		pan = size * 0.5 - r.get_center() * zoom
	queue_redraw()

func zoom_at(p: Vector2, k: float) -> void:
	var at := to_field(p)
	zoom = clampf(zoom * k, NEAR, FAR)
	pan = p - at * zoom
	queue_redraw()

func new_cell(at: Vector2, from := 0, dir := Vector2.RIGHT) -> void:
	tree.remember()
	var like := {}
	if from > 0: like.school = tree.cells[from].school
	elif not tree.cells.is_empty(): like.school = tree.cells[tree.cells.keys()[-1]].school
	var id := tree.add(tree.free_spot(at.snapped(Vector2.ONE * SkillTree.GRID), dir), like)
	if from > 0: tree.link(from, id)
	edited.emit()
	choose([id])

func _hover(id: int) -> void:
	if id == _over: return
	_over = id
	queue_redraw()
	pointed.emit(id)

# ================================================================ что под мышью
func cell_at(p: Vector2, extra := 0.0) -> int:
	var ids := tree.cells.keys()
	ids.reverse()
	for id: int in ids: if p.distance_to(to_screen(tree.cells[id].at)) <= radius(id) * zoom + 4.0 + extra: return id
	return 0

func chain_at(p: Vector2) -> Vector2i:
	for l in tree.links:
		var c := Geometry2D.get_closest_point_to_segment(p, to_screen(tree.cells[l.x].at), to_screen(tree.cells[l.y].at))
		if c.distance_to(p) < 9.0: return l
	return Vector2i.ZERO

## Плюсики есть у ячейки под мышью и у единственной выбранной.
func _with_plus() -> Array[int]:
	var out: Array[int] = []
	if trying or _drag != Drag.NONE: return out
	if _over > 0: out.append(_over)
	if chosen.size() == 1 and chosen[0] != _over: out.append(chosen[0])
	return out

func plus_at(id: int, side: Vector2) -> Vector2: return to_screen(tree.cells[id].at) + side * (radius(id) * zoom + PLUS + 5.0)

func _plus_under(p: Vector2) -> Array:
	for id in _with_plus():
		for s in SIDES: if p.distance_to(plus_at(id, s)) <= PLUS + 3.0: return [id, s]
	return []

# ================================================================ мышь
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton: _button(e)
	elif e is InputEventMouseMotion: _motion(e)

func _button(e: InputEventMouseButton) -> void:
	accept_event()
	if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_at(e.position, 1.12); return
	if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_at(e.position, 1.0 / 1.12); return
	if e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if e.pressed and _drag == Drag.NONE: _begin(Drag.PAN, e.position)
		elif not e.pressed and _drag == Drag.PAN: _drag = Drag.NONE
		return
	if e.button_index != MOUSE_BUTTON_LEFT: return
	if e.pressed: _press(e)
	else: _release(e)

func _begin(d: Drag, p: Vector2) -> void:
	_drag = d
	_from = p
	_moved = false

func _press(e: InputEventMouseButton) -> void:
	grab_focus()
	if _drag != Drag.NONE: return
	var p := e.position
	if trying:
		var id := cell_at(p)
		if id == 0: _begin(Drag.PAN, p); return
		if ready_made: tapped.emit(id); return
		if tree.taken.has(id): tree.give_back(id); Sfx.ui("hover")
		elif tree.take(id): Sfx.ui("click")
		else: return
		edited.emit()
		queue_redraw()
		return
	var plus := _plus_under(p)
	if not plus.is_empty():
		_hand = plus[0]
		_side = plus[1]
		_begin(Drag.LINK, p)
		return
	var id := cell_at(p)
	if id > 0:
		if e.shift_pressed:
			var now := chosen.duplicate()
			if now.has(id): now.erase(id)
			else: now.append(id)
			choose(now)
			return
		if not chosen.has(id): choose([id])
		_hand = id
		_start.clear()
		for q in chosen: _start[q] = tree.cells[q].at
		_begin(Drag.MOVE, p)
		return
	var l := chain_at(p)
	if l != Vector2i.ZERO: choose_chain(l); return
	if e.double_click: Sfx.ui("click"); new_cell(to_field(p)); return
	_begin(Drag.BOX if e.shift_pressed else Drag.PAN, p)

func _motion(e: InputEventMouseMotion) -> void:
	if _drag == Drag.NONE:
		# на плюсике мышь уже за краем ячейки, но ячейка остаётся под ней
		if _plus_under(e.position).is_empty(): _hover(cell_at(e.position))
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _over > 0 else CURSOR_ARROW
		queue_redraw()
		return
	if not _moved and e.position.distance_to(_from) < 5.0: return
	match _drag:
		Drag.PAN: pan += e.position - _from if not _moved else e.relative
		Drag.MOVE:
			if not _moved: tree.remember()
			var home: Vector2 = _start[_hand]
			var by := (home + (e.position - _from) / zoom).snapped(Vector2.ONE * SkillTree.GRID) - home
			for id: int in _start: tree.cells[id].at = _start[id] + by
		Drag.LINK: _hover(cell_at(e.position, 10.0))
	_moved = true
	queue_redraw()

func _release(e: InputEventMouseButton) -> void:
	var was := _drag
	_drag = Drag.NONE
	queue_redraw()
	match was:
		Drag.PAN: if not _moved and not trying and (not chosen.is_empty() or chain != Vector2i.ZERO): choose([])
		Drag.MOVE:
			if _moved: edited.emit()
			elif chosen.size() > 1: choose([_hand])
		Drag.BOX:
			var r := Rect2(to_field(_from), Vector2.ZERO).expand(to_field(e.position))
			var ids: Array[int] = []
			for id in tree.cells: if r.has_point(tree.cells[id].at): ids.append(id)
			choose(ids)
		Drag.LINK:
			var to := cell_at(e.position, 10.0)
			if not _moved: Sfx.ui("click"); new_cell(tree.cells[_hand].at + _side * SkillTree.STEP, _hand, _side)
			elif to == 0: Sfx.ui("click"); new_cell(to_field(e.position), _hand, _side)
			elif tree.may_link(_hand, to):
				tree.remember()
				tree.link(_hand, to)
				Sfx.ui("click")
				edited.emit()
				choose([to])

# ================================================================ рисунок
func _draw() -> void:
	if tree == null: return
	_place_roots()
	_draw_dots()
	if tree.cells.is_empty():
		draw_string(Look.TITLE, Vector2(0, size.y * 0.5), "Здесь пока пусто", HORIZONTAL_ALIGNMENT_CENTER, size.x, 48, Look.DIM)
		draw_string(Look.TEXT, Vector2(0, size.y * 0.5 + 46), "Щёлкни по полю дважды, и появится первая ячейка", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color(Look.DIM, 0.8))
	for l in tree.links: _draw_chain(l)
	if _drag == Drag.LINK and _moved: _draw_pull()
	for id in tree.cells: _draw_cell(id)
	for id in _with_plus(): for s in SIDES: _draw_plus(plus_at(id, s), SkillTree.COLORS[tree.cells[id].school])
	if _drag == Drag.BOX and _moved:
		var r := Rect2(_from, Vector2.ZERO).expand(get_local_mouse_position())
		draw_rect(r, Color(Look.MANA, 0.10))
		draw_rect(r, Color(Look.MANA, 0.7), false, 1.5)

func _draw_dots() -> void:
	var gap := SkillTree.GRID * 2.0 * (1.0 if zoom > 0.7 else 2.0)
	var a := (to_field(Vector2.ZERO) / gap).ceil() * gap
	var b := to_field(size)
	var x := a.x
	while x < b.x:
		var y := a.y
		while y < b.y:
			draw_rect(Rect2(to_screen(Vector2(x, y)) - Vector2.ONE, Vector2(2, 2)), Color(Look.LINE, 0.30))
			y += gap
		x += gap

func _draw_chain(l: Vector2i) -> void:
	var a := tree.cells[l.x]
	var b := tree.cells[l.y]
	var p := to_screen(a.at)
	var q := to_screen(b.at)
	var lit := l == chain
	var ca := SkillTree.COLORS[a.school]
	var cb := SkillTree.COLORS[b.school]
	var k := 0.62
	if trying: k = 1.0 if tree.taken.has(l.x) and tree.taken.has(l.y) else 0.45 if tree.taken.has(l.x) else 0.18
	if lit: ca = Color.WHITE; cb = Color.WHITE; k = 1.0
	var w := clampf(4.0 * zoom, 1.5, 6.0) * (1.5 if lit or trying and k == 1.0 else 1.0)
	draw_polyline_colors([_edge(l.x, q), _edge(l.y, p)], [Color(ca, k), Color(cb, k)], w, true)
	# стрелка посередине видимой части: куда ведёт цепь
	var way := (q - p).normalized()
	var free := p.distance_to(q) - (radius(l.x) + radius(l.y)) * zoom
	if free < 16.0: return
	var m := p + way * (radius(l.x) * zoom + free * 0.5)
	var s := clampf(9.0 * zoom, 5.0, 14.0)
	var side := Vector2(-way.y, way.x)
	draw_colored_polygon([m + way * s, m - way * s * 0.7 + side * s * 0.8, m - way * s * 0.7 - side * s * 0.8], Color(ca.lerp(cb, 0.5), minf(1.0, k + 0.25)))

## Откуда рисовать цепь: начало прозрачное, поэтому от его края, а не из середины.
func _edge(id: int, to: Vector2) -> Vector2:
	var p := to_screen(tree.cells[id].at)
	return p.move_toward(to, radius(id) * zoom) if tree.cells[id].kind == SkillTree.Kind.ROOT else p

func _draw_pull() -> void:
	var c := SkillTree.COLORS[tree.cells[_hand].school]
	var to := get_local_mouse_position()
	var target := _over if tree.may_link(_hand, _over) else 0
	if target > 0: to = to_screen(tree.cells[target].at)
	draw_line(_edge(_hand, to), to, Color(c, 0.9), 3.0, true)
	if target == 0 and _over == 0: draw_arc(to, SkillTree.RADIUS[0] * zoom, 0, TAU, 40, Color(c, 0.8), 2.0, true)

func _draw_cell(id: int) -> void:
	var c := tree.cells[id]
	var p := to_screen(c.at)
	var r := radius(id) * zoom
	var col := SkillTree.COLORS[c.school]
	var has := tree.taken.has(id)
	var open := has or not trying or tree.opens(id, tree.taken)
	var on := chosen.has(id) and (ready_made or not trying)
	var hot := id == _over
	if c.kind != SkillTree.Kind.ROOT and (on or hot or trying and has):
		var h := r * (2.5 if on or trying and has else 2.1)
		draw_texture_rect(_halo, Rect2(p - Vector2.ONE * h, Vector2.ONE * h * 2.0), false, Color(col, 0.9 if on or has and trying else 0.5))
	var fill := Look.INK.lerp(col, 0.55 if trying and has else 0.20)
	var edge := col if open else Color(col, 0.35)
	if on: edge = Color.WHITE
	var w := clampf((4.0 if on or has and trying else 3.0) * zoom, 1.2, 6.0)
	if c.kind != SkillTree.Kind.ROOT: _shape(SkillTree.Kind.PASSIVE if c.round else c.kind, p, r, Look.INK.lerp(fill, 1.0 if open else 0.5), edge, w)
	if c.kind == SkillTree.Kind.KNOT: draw_arc(p, r * 0.82, 0, TAU, 56, Color(edge, edge.a * 0.55), w * 0.5, true)
	var tex := icon(c.icon)
	if tex:
		var s := r * (1.25 if c.kind != SkillTree.Kind.PASSIVE else 1.2)
		draw_texture_rect(tex, Rect2(p - Vector2.ONE * s * 0.5, Vector2.ONE * s), false, Color(1, 1, 1, 1.0 if open else 0.35))
	elif c.kind != SkillTree.Kind.ROOT: draw_circle(p, r * 0.16, Color(col, edge.a * 0.8), true, -1.0, true)
	if int(c.cost) != 1 and not (ready_made and int(c.cost) == 0): _badge(p + Vector2(0.75, -0.75) * r, str(int(c.cost)), col, open)
	if c.all and tree.before(id).size() > 1: _badge(p + Vector2(-0.75, -0.75) * r, "все", col, open)
	if zoom < 0.45 or c.name == "": return
	var fs := maxi(11, roundi((34.0 if c.kind == SkillTree.Kind.ROOT else 20.0) * zoom))
	var wide := NAME_WIDTH * zoom
	var at := p + Vector2(-wide * 0.5, r + fs * 1.15 + (PLUS * 2.0 + 4.0 if _with_plus().has(id) else 0.0))      # нижний плюсик подпись не закрывает
	draw_multiline_string_outline(Look.BOLD, at, c.name, HORIZONTAL_ALIGNMENT_CENTER, wide, fs, 3, maxi(4, roundi(7 * zoom)), Color(0.028, 0.036, 0.055, 0.9))
	draw_multiline_string(Look.BOLD, at, c.name, HORIZONTAL_ALIGNMENT_CENTER, wide, fs, 3, Look.PALE if open else Color(Look.DIM, 0.6))

## Начало живое: под ячейкой лежит картинка с шейдером, она шевелится сама и мышь не ловит.
func _place_roots() -> void:
	for id: int in _roots.keys():
		if tree.cells.has(id) and tree.cells[id].kind == SkillTree.Kind.ROOT: continue
		_roots[id].queue_free()
		_roots.erase(id)
	for id in tree.cells:
		if tree.cells[id].kind != SkillTree.Kind.ROOT: continue
		if not _roots.has(id):
			var q := ColorRect.new()
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q.show_behind_parent = true
			var m := ShaderMaterial.new()
			m.shader = SH_ROOT
			m.set_shader_parameter("noise_tex", preload("res://assets/textures/noise.png"))
			m.set_shader_parameter("field", ROOT_FIELD)
			q.material = m
			add_child(q)
			_roots[id] = q
		var r := radius(id) * zoom * ROOT_FIELD
		_roots[id].position = to_screen(tree.cells[id].at) - Vector2.ONE * r
		_roots[id].size = Vector2.ONE * r * 2.0
		_roots[id].material.set_shader_parameter("tint", SkillTree.COLORS[tree.cells[id].school])
		_roots[id].material.set_shader_parameter("lit", 1.0 if id == _over or chosen.has(id) else 0.0)

## Пассивка и сходка круглые, скилл ромбом со срезанными углами: видно без подписи.
func _shape(kind: int, p: Vector2, r: float, fill: Color, edge: Color, w: float) -> void:
	if kind != SkillTree.Kind.SKILL:
		draw_circle(p, r, fill, true, -1.0, true)
		draw_arc(p, r, 0, TAU, 56, edge, w, true)
		return
	var pts := PackedVector2Array()
	for i in 4:
		var tip := Vector2.from_angle(i * PI * 0.5) * r * 1.22
		var turn := tip.orthogonal() * 0.16
		pts.append(p + tip * 0.84 + turn)
		pts.append(p + tip * 0.84 - turn)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, edge, w, true)

func _badge(p: Vector2, text: String, col: Color, open: bool) -> void:
	if zoom < 0.45: return
	var fs := maxi(10, roundi(17.0 * zoom))
	var wide := Look.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(p - Vector2(wide * 0.5 + 6 * zoom, fs * 0.66), Vector2(wide + 12 * zoom, fs * 1.32))
	draw_style_box(Look.box(Look.INK, Color(col, 1.0 if open else 0.35), 2, 20), r)
	draw_string(Look.BOLD, Vector2(p.x - wide * 0.5, p.y + fs * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Look.PALE, 1.0 if open else 0.5))

func _draw_plus(p: Vector2, col: Color) -> void:
	var hot := p.distance_to(get_local_mouse_position()) <= PLUS + 3.0
	draw_circle(p, PLUS, col if hot else Look.INK.lerp(col, 0.25), true, -1.0, true)
	draw_arc(p, PLUS, 0, TAU, 32, col, 2.0, true)
	var c := Look.INK if hot else Look.PALE
	draw_line(p - Vector2(6, 0), p + Vector2(6, 0), c, 2.5)
	draw_line(p - Vector2(0, 6), p + Vector2(0, 6), c, 2.5)

func icon(id: String) -> Texture2D:
	if id == "": return null
	if not _icons.has(id):
		var path := "res://assets/icons/%s.svg" % id
		_icons[id] = load(path) if id.is_valid_identifier() and ResourceLoader.exists(path) else null
	return _icons[id]
