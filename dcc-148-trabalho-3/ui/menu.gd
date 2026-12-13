extends ScreenBase

func _ready() -> void:
	super()
	hide()
	$CenterContainer/Panel/Content/Buttons/ResetButton.pressed.connect(_on_restart)
	$CenterContainer/Panel/Content/Buttons/QuitButon.pressed.connect(GameManager.quit)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_set_open(not visible)

func _set_open(open: bool) -> void:
	visible = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		$CenterContainer/Panel/Content/Buttons/ResetButton.grab_focus()

func _on_restart() -> void:
	GameManager.defeat()


func _on_continue_button_button_down() -> void:
	hide()
