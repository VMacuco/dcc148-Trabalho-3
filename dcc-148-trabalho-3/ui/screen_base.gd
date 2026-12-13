class_name ScreenBase
extends Control

@export_multiline var body := ""

@onready var _title: Label = $CenterContainer/Panel/Content/Title
@onready var _body: RichTextLabel = $CenterContainer/Panel/Content/Body

func _ready() -> void:
	if body != "":
		_body.text = body
	_body.visible = _body.text != ""
