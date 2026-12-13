extends Control

signal closed

const LIGHT_MAX := 4.0          ## multiplicador quando o slider está em 100
const BRIGHT_MIN := 0.8
const BRIGHT_MAX := 2.0

@onready var _light: HSlider = $CenterContainer/PanelContainer/Content/Rows/LightRow/HSlider
@onready var _bright: HSlider = $CenterContainer/PanelContainer/Content/Rows/BrightRow/HSlider
@onready var _master: HSlider = $CenterContainer/PanelContainer/Content/Rows/MasterRow/HSlider
@onready var _music: HSlider = $CenterContainer/PanelContainer/Content/Rows/MusicRow/HSlider
@onready var _sfx: HSlider = $CenterContainer/PanelContainer/Content/Rows/SFXRow/HSlider
@onready var _back: Button = $CenterContainer/PanelContainer/Content/Rows/BackButton

@onready var _light_value: Label = $CenterContainer/PanelContainer/Content/Rows/LightRow/Value
@onready var _bright_value: Label = $CenterContainer/PanelContainer/Content/Rows/BrightRow/value
@onready var _master_value: Label = $CenterContainer/PanelContainer/Content/Rows/MasterRow/value
@onready var _music_value: Label = $CenterContainer/PanelContainer/Content/Rows/MusicRow/value
@onready var _sfx_value: Label = $CenterContainer/PanelContainer/Content/Rows/SFXRow/value


func _ready() -> void:
	# 1. valores iniciais (antes de conectar, para não regravar o arquivo)
	_light.value = Settings.light_boost / LIGHT_MAX * 100.0
	_bright.value = inverse_lerp(BRIGHT_MIN, BRIGHT_MAX, Settings.brightness) * 100.0
	_master.value = Settings.volumes["Master"] * 100.0
	_music.value = Settings.volumes["Music"] * 100.0
	_sfx.value = Settings.volumes["SFX"] * 100.0
	_refresh_labels()

	# 2. conexões
	_light.value_changed.connect(func(v: float) -> void:
		Settings.set_light_boost(v / 100.0 * LIGHT_MAX)
		_refresh_labels())
	_bright.value_changed.connect(func(v: float) -> void:
		Settings.set_brightness(lerpf(BRIGHT_MIN, BRIGHT_MAX, v / 100.0))
		_refresh_labels())
	_master.value_changed.connect(func(v: float) -> void:
		Settings.set_volume("Master", v / 100.0)
		_refresh_labels())
	_music.value_changed.connect(func(v: float) -> void:
		Settings.set_volume("Music", v / 100.0)
		_refresh_labels())
	_sfx.value_changed.connect(func(v: float) -> void:
		Settings.set_volume("SFX", v / 100.0)
		_refresh_labels())

	_back.pressed.connect(func() -> void: closed.emit())
	_back.grab_focus()


func _refresh_labels() -> void:
	_light_value.text = str(roundi(_light.value))
	_bright_value.text = str(roundi(_bright.value))
	_master_value.text = str(roundi(_master.value))
	_music_value.text = str(roundi(_music.value))
	_sfx_value.text = str(roundi(_sfx.value))
