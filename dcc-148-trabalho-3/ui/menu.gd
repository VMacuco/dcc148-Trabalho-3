extends ScreenBase

const OPTIONS_SCENE := preload("res://ui/Options.tscn")   # confira o nome do arquivo

@onready var _reset_button: Button = $CenterContainer/Panel/Content/Buttons/ResetButton
@onready var _options_button: Button = $CenterContainer/Panel/Content/Buttons/Options
@onready var _continue_button: Button = $CenterContainer/Panel/Content/Buttons/ContinueButton
@onready var _quit_button: Button = $CenterContainer/Panel/Content/Buttons/QuitButon

var _options: Node


func _ready() -> void:
	super()
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_continue_button.pressed.connect(func() -> void: _set_open(false))
	_options_button.pressed.connect(_open_options)
	_reset_button.pressed.connect(_on_restart)
	_quit_button.pressed.connect(GameManager.quit)


func _unhandled_input(event: InputEvent) -> void:
	if _options != null:
		return   # as opções tratam o próprio Esc
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_set_open(not visible)


func _set_open(open: bool) -> void:
	visible = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_continue_button.grab_focus()


func _open_options() -> void:
	print("open options")
	_options = OPTIONS_SCENE.instantiate()
	_options.closed.connect(_close_options)
	add_child(_options)
	get_tree().paused = true


func _close_options() -> void:
	get_tree().paused = false
	_options.queue_free()
	_options = null
	_options_button.grab_focus()


func _on_restart() -> void:
	get_tree().paused = false
	GameManager.go_menu()
