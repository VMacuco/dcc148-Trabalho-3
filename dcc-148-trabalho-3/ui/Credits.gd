extends ScreenBase


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	MusicManager.play_menu()
	super()
	$CenterContainer/Panel/Content/Buttons/MenuButton.pressed.connect(GameManager.go_menu)
	$CenterContainer/Panel/Content/Buttons/QuitButton.pressed.connect(GameManager.quit)
	$CenterContainer/Panel/Content/Buttons/MenuButton.grab_focus()
