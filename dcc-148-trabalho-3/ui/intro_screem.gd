extends ScreenBase

var _can_skip := false

func _ready() -> void:
	MusicManager.play_menu()
	super()
	print("body export: [", body, "]")
	print("nó Body: classe=", _body.get_class(), " texto=[", _body.text.left(30), "] visível=", _body.visible, " tamanho=", _body.size)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# pequena pausa para um toque acidental não pular a intro
	await get_tree().create_timer(0.3).timeout
	_can_skip = true

func _input(event: InputEvent) -> void:
	if not _can_skip:
		return
	var pressed := (event is InputEventKey or event is InputEventMouseButton) \
			and event.is_pressed() and not event.is_echo()
	if pressed:
		_can_skip = false
		get_viewport().set_input_as_handled()
		GameManager.go_menu()
