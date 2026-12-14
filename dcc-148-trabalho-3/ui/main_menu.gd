extends ScreenBase

const OPTIONS_SCENE = preload("res://ui/Options.tscn")
const CONTROL_SCENE = preload("res://ui/Control_Scene.tscn")

@onready var _start_button: Button = $"CenterContainer/Panel/Content/Buttons/Start Button"
@onready var _buttons: Control = $CenterContainer/Panel/Content/Buttons
@onready var _prompt: Control = $NamePrompt
@onready var _name_edit: LineEdit = $NamePrompt/PanelContainer/VBoxContainer/LineEdit
@onready var _ok_button: Button = $NamePrompt/PanelContainer/VBoxContainer/HBoxContainer/OKButton
@onready var _cancel_button: Button = $NamePrompt/PanelContainer/VBoxContainer/HBoxContainer/CancelButton
@onready var _options_button: Button = $CenterContainer/Panel/Content/Buttons/Options
@onready var _control_button: Button = $CenterContainer/Panel/Content/Buttons/Controles

func _ready() -> void:
	MusicManager.play_menu()
	super()
	_prompt.hide()
	_start_button.pressed.connect(_open_prompt)
	_options_button.pressed.connect(_open_options)   
	$CenterContainer/Panel/Content/Buttons/Credits.pressed.connect(GameManager.go_credits)
	$CenterContainer/Panel/Content/Buttons/Quit.pressed.connect(GameManager.quit)
	_ok_button.pressed.connect(_confirm)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _confirm())
	_cancel_button.pressed.connect(_close_prompt)
	_control_button.pressed.connect(_open_controls)
	_start_button.grab_focus()

func _open_prompt() -> void:
	_prompt.show()
	_buttons.hide()
	_name_edit.grab_focus()

func _close_prompt() -> void:
	_prompt.hide()
	_buttons.show()
	_start_button.grab_focus()

func _confirm() -> void:
	PlayerManager.player_name = _name_edit.text.strip_edges()
	GameManager.start_game()

func _open_options() -> void:
	var o := OPTIONS_SCENE.instantiate()
	o.closed.connect(func() -> void:
		o.queue_free()
		_options_button.grab_focus())
	add_child(o)

func _open_controls()->void:
	var c := CONTROL_SCENE.instantiate()
	c.closed.connect(func()->void:
		c.queue_free())
	add_child(c)
