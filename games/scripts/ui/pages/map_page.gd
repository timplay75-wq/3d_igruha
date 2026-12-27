extends Page
## Выбор карты: карточки с картинкой. Нажал, и на заставке карта уже другая.

const WIDE := 420

func build() -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 16)
	for id: String in Maps.LIST: g.add_child(_card(id))
	add_child(Ui.scroll(g))
	var low := Ui.line(24)
	low.custom_minimum_size.y = 44
	add_child(low)
	var posts := choice("Стража стоит", Outpost.POSTS, func() -> int: return Settings.posts, func(i: int) -> void:
		Settings.posts = i
		Settings.save_roster(), -1, 180)
	posts.custom_minimum_size.x = 860
	low.add_child(posts)
	var wait := Ui.note("Карта сменится со следующего боя.", 22)
	wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	low.add_child(wait)
	watch(func() -> void:
		posts.visible = Settings.map == "outpost"
		wait.visible = waits() and duel.arena.id != Settings.map)

func _card(id: String) -> Control:
	var v := Ui.column(0, 2)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(WIDE - 16, 164)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var file := "res://assets/maps/%s.jpg" % id
	if ResourceLoader.exists(file): pic.texture = load(file)
	v.add_child(pic)
	var name_ := Look.label(Maps.LIST[id].title, 27, Look.BOLD, Color.WHITE)
	v.add_child(name_)
	var text := Ui.note(Maps.LIST[id].note, 19)
	text.max_lines_visible = 2
	v.add_child(text)
	var b := Ui.tile(Vector2(WIDE, 252), v, func() -> void:
		duel.choose_map(id)
		touch(), 8)
	b.name = id
	watch(func() -> void:
		var here := id == Settings.map
		Ui.tint(b, Look.MANA, here, 0.22 if here else 0.0)
		pic.modulate = Color.WHITE if here else Color(0.80, 0.82, 0.86))
	return b
