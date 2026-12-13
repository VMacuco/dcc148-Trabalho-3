extends ScreenBase

func _ready() -> void:
	super()
	_body.show()
	#%MenuButton.pressed.connect(GameManager.go_menu)
	#%CreditsButton.pressed.connect(GameManager.go_credits)
	#%QuitButton.pressed.connect(GameManager.quit)
	$CenterContainer/Panel/Content/Buttons/MenuButton.grab_focus()
