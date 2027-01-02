extends Page
## Лагеря гоблинов: выбрал размер и сложность, игра предлагает готовые составы, каждый на своей карте. Правила лежат в Camps.

const WIDE := 420

func build() -> void:
	if Camps.offers.is_empty(): _deal(false)
	var sizes := Camps.SIZES.keys()
	add_child(choice("Размер", sizes.map(func(id: String) -> String: return Camps.SIZES[id].title), func() -> int: return sizes.find(Camps.size), func(i: int) -> void: Camps.size = sizes[i]; _deal(), -1, 150))
	add_child(choice("Сложность", Camps.STEPS, func() -> int: return Camps.step, func(i: int) -> void: Camps.step = i; _deal(), -1, 150))
	add_child(choice("Где", Camps.WHERE, func() -> int: return Camps.where, func(i: int) -> void: Camps.where = i; _deal(), -1, 150))
	var limits := Ui.note("", 21)
	add_child(limits)
	watch(func() -> void: limits.text = _limits())
	var g := Ui.line(20)
	for i in Camps.OFFERS: g.add_child(_offer(i))
	add_child(g)
	var low := Ui.line(24)
	low.add_child(Ui.button("Другие варианты", func() -> void: _deal(); touch(), Vector2(290, 48)))
	var wait := Ui.note("", 22)
	wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	low.add_child(wait)
	watch(func() -> void: wait.text = "Лагерь сменится со следующего боя." if waits() else "Победишь, и Enter даст новый лагерь такого же размера и сложности.")
	add_child(low)
	add_child(Ui.note("Очки: " + ", ".join(Foes.LIST.keys().filter(func(id: String) -> bool: return Camps.POINTS.has(id)).map(func(id: String) -> String: return "%s %d" % [Foes.LIST[id].title.to_lower(), Camps.POINTS[id]])) + ".", 20))

## Новые предложения, первое сразу выбрано. take: сразу и поставить его на заставке.
func _deal(take := true) -> void:
	Camps.offers = Camps.deal()
	if take: duel.choose_camp(Camps.offers[0])

## Правила выбранного размера и ступени одной строкой.
func _limits() -> String:
	var q: Dictionary = Camps.SIZES[Camps.size]
	var all := Camps.mixes(Camps.size, Camps.step)
	var span := func(id: String) -> String:
		var lo: int = all.map(func(m: Dictionary) -> int: return m.get(id, [0, 0])[0]).min()
		var hi: int = all.map(func(m: Dictionary) -> int: return m.get(id, [0, 0])[1]).max()
		return str(lo) if lo == hi else "%d–%d" % [lo, hi]
	var p: Array = q.steps[Camps.step].points
	return "%d–%d очков, гоблинов %d–%d. Хобгоблинов %s, шаманов %s, с камнями и луком %d–%d, ближних не меньше половины." % [p[0], p[1], q.heads[0], q.heads[1], span.call("hob"), span.call("magic"), q.far[0], q.far[1]]

func _offer(i: int) -> Control:
	var v := Ui.column(0, 2)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(WIDE - 16, 164)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	var name_ := Look.label("", 27, Look.BOLD, Color.WHITE)
	v.add_child(name_)
	var sum := Look.label("", 21, Look.BOLD, Look.FIRE)
	v.add_child(sum)
	var who := Ui.note("", 20)
	v.add_child(who)
	var b := Ui.tile(Vector2(WIDE, 400), v, func() -> void:
		duel.choose_camp(Camps.offers[i])
		touch(), 8)
	b.name = "offer%d" % i
	watch(func() -> void:
		var q: Dictionary = Camps.offers[i]
		var here := Camps.now == q and Camps.untouched()
		var file := "res://assets/maps/%s.jpg" % q.map
		pic.texture = load(file) if ResourceLoader.exists(file) else null
		name_.text = Maps.title_of(q.map)
		var n := Camps.heads(q.kinds)
		sum.text = "%s, %s" % [Camps.words(Camps.sum(q.kinds)), Roster.many(n, Foes.LIST.goblin.words)]
		who.text = "\n".join(Foes.LIST.keys().filter(func(id: String) -> bool: return q.kinds.has(id)).map(func(id: String) -> String: return Roster.many(q.kinds[id], Foes.LIST[id].words)))
		Ui.tint(b, Look.MANA, here, 0.22 if here else 0.0)
		pic.modulate = Color.WHITE if here else Color(0.80, 0.82, 0.86))
	return b
