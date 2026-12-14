extends ScreenBase

@onready var backButton : Button = $CenterContainer/Panel/Content/Buttons/Voltar

signal closed

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super()
	backButton.pressed.connect(func() -> void: closed.emit())
	backButton.grab_focus()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
