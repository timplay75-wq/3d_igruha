extends Node
## Автозагрузка Sfx. Проигрывает звуки из assets/audio. Варианты "имя_1", "имя_2" выбираются случайно.
## Файлы собраны скриптом tools/build_audio.py.

const DIR := "res://assets/audio/"

var _bank := {}                       ## имя -> Array[AudioStream]
var _ui := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _heart := AudioStreamPlayer.new()
var _music_want := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Sfx", "Music", "Clear"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	# когда гремит всё сразу, общий ограничитель не даёт звуку хрипеть
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)
	# при замедлении шум боя и музыка глохнут, а шина Clear остаётся чистой
	for b: String in ["Sfx", "Music"]:
		var i := AudioServer.get_bus_index(b)
		if AudioServer.get_bus_effect_count(i) > 0: continue
		AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
		AudioServer.set_bus_effect_enabled(i, 0, false)
	for f in ResourceLoader.list_directory(DIR):
		if not (f.ends_with(".wav") or f.ends_with(".ogg")): continue
		var n := f.get_basename()
		var s: AudioStream = load(DIR + f)
		if s is AudioStreamOggVorbis: (s as AudioStreamOggVorbis).loop = true
		var key := n.substr(0, n.length() - 2) if n.length() > 2 and n[-2] == "_" and n[-1].is_valid_int() else n
		if not _bank.has(key): _bank[key] = []
		_bank[key].append(s)
	_ui.bus = "Sfx"
	_ui.max_polyphony = 4
	add_child(_ui)
	for q: Array in [[_music, "music_battle", "Music"], [_wind, "wind_loop", "Sfx"], [_heart, "heart_loop", "Sfx"]]:
		q[0].stream = _pick(q[1])
		q[0].bus = q[2]
		q[0].volume_db = -80.0
		add_child(q[0])
	Settings.apply()
	if DisplayServer.get_name() == "headless": return
	_music.play()
	_wind.volume_db = 0.0
	_wind.play()

func _process(dt: float) -> void:
	_music.volume_linear = move_toward(_music.volume_linear, _music_want, dt * 0.5)

func _pick(n: String) -> AudioStream:
	var a: Array = _bank.get(n, [])
	if a.is_empty():
		push_warning("нет звука " + n)
		return null
	return a[randi() % a.size()]

## Звук в точке мира.
func play(n: String, at: Vector3, vol := 0.0, pitch := 1.0, spread := 0.05) -> void:
	if Fx.world == null or DisplayServer.get_name() == "headless": return
	var p := _player(n, vol, pitch * randf_range(1.0 - spread, 1.0 + spread))
	p.position = at
	Fx.world.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

## Петля, привязанная к узлу. Громкостью управляет тот, кто завёл.
func loop(n: String, parent: Node3D, vol := -80.0) -> AudioStreamPlayer3D:
	var p := _player(n, vol, 1.0)
	parent.add_child(p)
	if DisplayServer.get_name() != "headless": p.play(randf() * 2.0)
	return p

func _player(n: String, vol: float, pitch: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _pick(n)
	p.bus = "Sfx"
	p.volume_db = vol
	p.pitch_scale = pitch
	p.unit_size = 11.0
	p.max_db = 3.0
	p.panning_strength = 0.65
	p.attenuation_filter_cutoff_hz = 20500.0
	return p

## Звук без места: меню, начало боя, победа.
func flat(n: String, vol := 0.0, bus := "Sfx") -> void:
	if DisplayServer.get_name() == "headless": return
	var p := AudioStreamPlayer.new()
	p.stream = _pick(n)
	p.bus = bus
	p.volume_db = vol
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

## Тоже без места, но при замедлении не глохнет.
func clear(n: String, vol := 0.0) -> void: flat(n, vol, "Clear")

## Насколько мир оглох: 0 слышно как всегда, 1 глухо и ниже.
func hush(k: float) -> void:
	AudioServer.playback_speed_scale = lerpf(1.0, 0.62, k)
	for b: String in ["Sfx", "Music"]:
		var i := AudioServer.get_bus_index(b)
		AudioServer.set_bus_effect_enabled(i, 0, k > 0.0)
		(AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(0.035, k)

## Ветер, который слышно везде: в пещере его почти нет.
func breeze(k: float) -> void: _wind.volume_linear = k

func ui(n: String) -> void: flat("ui_" + n)
func music(k: float) -> void: _music_want = k

## Стук сердца, когда здоровья мало: 0 тихо, 1 совсем плохо.
func heart(k: float) -> void:
	if k > 0.0 and not _heart.playing: _heart.play()
	elif k <= 0.0 and _heart.playing: _heart.stop()
	_heart.volume_linear = k
	_heart.pitch_scale = 1.0 + 0.35 * k
