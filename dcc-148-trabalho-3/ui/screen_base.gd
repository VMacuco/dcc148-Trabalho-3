class_name ScreenBase
extends Control

@export var title := "Título"
@export_multiline var body := ""

@onready var _title: Label = $CenterContainer/Panel/Content/Title
@onready var _body: Label = $CenterContainer/Panel/Content/Body

func _ready() -> void:
	_title.text = title
	_body.text = body
	_body.visible = body != ""
