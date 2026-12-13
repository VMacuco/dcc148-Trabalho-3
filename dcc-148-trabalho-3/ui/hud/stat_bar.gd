class_name StatBar
extends Control

@export_group("Texturas")
@export var icon_texture: Texture2D
@export var frame_texture: Texture2D
@export var fill_texture: Texture2D
@export var fill_offset := Vector2.ZERO   ## alinha o preenchimento dentro da moldura

@export_group("Layout")
@export var ui_scale := 2.0
@export var gap := 4.0

@export_group("Animação")
@export var trail_delay := 0.4   ## espera antes da barra clara descer
@export var trail_time := 0.5
@export var trail_tint := Color(1.0, 1.0, 1.0, 0.6)

@onready var _content: Control = $Content
@onready var _icon: TextureRect = $Content/Icon
@onready var _bars: Control = $Content/Bars
@onready var _trail: TextureProgressBar = $Content/Bars/Trail
@onready var _bar: TextureProgressBar = $Content/Bars/Bar
@onready var _value: Label = $Content/Bars/Value

var _tween: Tween
var _fx_tween: Tween


func _ready() -> void:
	_icon.texture = icon_texture

	_trail.texture_under = frame_texture
	_trail.texture_progress = fill_texture
	_trail.texture_progress_offset = fill_offset
	_trail.tint_progress = trail_tint

	_bar.texture_under = null
	_bar.texture_progress = fill_texture
	_bar.texture_progress_offset = fill_offset

	for b: TextureProgressBar in [_trail, _bar]:
		b.nine_patch_stretch = false
		b.stretch_margin_left = 0
		b.custom_minimum_size = Vector2.ZERO

	_layout()


func _layout() -> void:
	var icon_size := icon_texture.get_size() if icon_texture else Vector2.ZERO
	var bar_size := frame_texture.get_size() if frame_texture else Vector2(100.0, 16.0)
	var fill_size := fill_texture.get_size() if fill_texture else bar_size

	_icon.position = Vector2(0.0, (bar_size.y - icon_size.y) * 0.5)
	_icon.size = icon_size

	_bars.position = Vector2(icon_size.x + gap, 0.0)
	_bars.size = bar_size

	for c: Control in [_trail, _bar]:
		c.position = Vector2.ZERO
		c.size = bar_size

	# texto sobre o miolo da barra (a área do preenchimento)
	_value.position = Vector2(fill_offset.x, 0.0)
	_value.size = Vector2(fill_size.x, bar_size.y)

	_content.position = Vector2.ZERO
	_content.scale = Vector2(ui_scale, ui_scale)
	custom_minimum_size = Vector2(
		icon_size.x + gap + bar_size.x,
		maxf(icon_size.y, bar_size.y)) * ui_scale


## Define os valores sem animar (use ao iniciar a HUD).
func setup(current: float, maximum: float) -> void:
	_bar.max_value = maximum
	_trail.max_value = maximum
	_bar.value = current
	_trail.value = current
	_update_text(current, maximum)


## Liga aos sinais hp_changed / mp_changed.
func set_values(current: float, maximum: float) -> void:
	_bar.max_value = maximum
	_trail.max_value = maximum
	_update_text(current, maximum)

	if _tween:
		_tween.kill()

	if current < _bar.value:
		# dano ou gasto: a barra cheia desce rápido; a clara espera e a alcança
		_tween = create_tween()
		_tween.tween_property(_bar, "value", current, 0.12)
		_tween.tween_interval(trail_delay)
		_tween.tween_property(_trail, "value", current, trail_time)
	else:
		# cura ou regeneração (chega todo frame): sem animação
		_bar.value = current
		_trail.value = current


## Flash vermelho curto (dano).
func flash() -> void:
	_pulse(Color(1.8, 0.5, 0.5), 0.25)


## Pisca branco (falta de PM).
func blink() -> void:
	_pulse(Color(2.0, 2.0, 2.0), 0.3)


func _pulse(color: Color, time: float) -> void:
	if _fx_tween:
		_fx_tween.kill()
	modulate = color
	_fx_tween = create_tween()
	_fx_tween.tween_property(self, "modulate", Color.WHITE, time)


func _update_text(current: float, maximum: float) -> void:
	_value.text = "%d/%d" % [ceili(current), int(maximum)]
