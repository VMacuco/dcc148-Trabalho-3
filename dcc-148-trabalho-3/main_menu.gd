extends ScreenBase

func _ready() -> void:
	super()
	#%StartButton.pressed.connect(_open_prompt)
	#%CreditsButton.pressed.connect(GameFlow.go_credits)
	#%QuitButton.pressed.connect(GameFlow.quit)
	#%OkButton.pressed.connect(_confirm)
	#%NameEdit.text_submitted.connect(func(_t: String) -> void: _confirm())
	#%CancelButton.pressed.connect(_close_prompt)
	#%StartButton.grab_focus()

func _open_prompt() -> void:
	%NamePrompt.show()
	%Buttons.hide()
	%NameEdit.grab_focus()

func _close_prompt() -> void:
	%NamePrompt.hide()
	%Buttons.show()
	%StartButton.grab_focus()

func _confirm() -> void:
	#GameFlow.player_name = %NameEdit.text.strip_edges()
	#GameFlow.start_game()
	pass
