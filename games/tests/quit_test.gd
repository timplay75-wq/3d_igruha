extends Node
## Выход из игры, пока движок ещё собирает шейдеры. Прошло, если программа закрылась сама, поэтому запускать с пределом времени.
## timeout 20 godot --headless --path . res://tests/quit_test.tscn -- how=leave
## how: leave (кнопка в меню), close (крестик окна), bare (как было раньше: движок 4.7 зависает)

func _ready() -> void:
	var how := "leave"
	for s in OS.get_cmdline_user_args(): if s.begins_with("how="): how = s.substr(4)
	# вместо шейдеров: такая же очередь дел, до которых у потоков ещё не дошли руки
	for i in 24: WorkerThreadPool.add_task(OS.delay_msec.bind(40))
	print("итог: да 1, нет 0, выходим (%s)" % how)
	match how:
		"leave": Settings.leave()
		"close":
			get_window().propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			get_window().close_requested.emit()
		"bare": get_tree().quit()
