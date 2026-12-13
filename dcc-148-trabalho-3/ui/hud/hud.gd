extends CanvasLayer

@onready var _hp: StatBar = $Root/Bars/HpBar
@onready var _mp: StatBar = $Root/Bars/MpBar
@onready var _flash: ColorRect = $Root/DamageFlash

var _flash_tween: Tween


func _ready() -> void:
	# o PlayerManager já fez reset() antes da HUD existir: lê o estado atual
	hide()
	GameManager.run_ended.connect(hide)
	GameManager.run_started.connect(show)
	_hp.setup(PlayerManager.HP, PlayerManager.MAX_HP)
	_mp.setup(PlayerManager.MP, PlayerManager.MAX_MP)
	PlayerManager.hp_changed.connect(_hp.set_values)
	PlayerManager.mp_changed.connect(_mp.set_values)
	PlayerManager.damaged.connect(_on_damaged)
	PlayerManager.MP_insuficient.connect(_mp.blink)


func _on_damaged(amount: float) -> void:
	_hp.flash()
	if _flash_tween:
		_flash_tween.kill()
	# golpes maiores = flash mais forte (entre 0,15 e 0,40)
	_flash.color.a = clampf(0.15 + amount / PlayerManager.MAX_HP, 0.15, 0.4)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.35)
