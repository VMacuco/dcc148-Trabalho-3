extends ScreenBase

@onready var _start_button: Button = $"CenterContainer/Panel/Content/Buttons/Start Button"
@onready var _buttons: Control = $CenterContainer/Panel/Content/Buttons
@onready var _prompt: Control = $NamePrompt
@onready var _name_edit: LineEdit = $NamePrompt/PanelContainer/VBoxContainer/LineEdit
@onready var _ok_button: Button = $NamePrompt/PanelContainer/VBoxContainer/HBoxContainer/OKButton
@onready var _cancel_button: Button = $NamePrompt/PanelContainer/VBoxContainer/HBoxContainer/CancelButton

func _ready() -> void:
	MusicManager.play_menu()
	super()
	_prompt.hide()
	_start_button.pressed.connect(_open_prompt)
	$CenterContainer/Panel/Content/Buttons/Credits.pressed.connect(GameManager.go_credits)
	$CenterContainer/Panel/Content/Buttons/Quit.pressed.connect(GameManager.quit)
	_ok_button.pressed.connect(_confirm)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _confirm())
	_cancel_button.pressed.connect(_close_prompt)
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
