extends ScreenBase

func _ready() -> void:
	MusicManager.play_menu()
	super()
	_body.show()
	$CenterContainer/Panel/Content/Buttons/MenuButton.pressed.connect(GameManager.go_menu)
	$CenterContainer/Panel/Content/Buttons/CredtisButton.pressed.connect(GameManager.go_credits)
	$CenterContainer/Panel/Content/Buttons/QuitButton.pressed.connect(GameManager.quit)
	$CenterContainer/Panel/Content/Buttons/MenuButton.grab_focus()
