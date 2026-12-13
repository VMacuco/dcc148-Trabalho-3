extends CanvasLayer

func _ready() -> void:
	hide()
	#%RestartButton.pressed.connect(_on_restart)
	#%QuitButton.pressed.connect(GameManager.quit)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_set_open(not visible)

func _set_open(open: bool) -> void:
	visible = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		%RestartButton.grab_focus()

#func _on_restart() -> void:
	#GameManager.go_menu()
