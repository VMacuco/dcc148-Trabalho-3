class_name Skeleton
extends BaseMob
## Mob padrão do MVP: Esqueleto com Behavior Tree completa e abertura de portas.

func _ready() -> void:
	add_to_group(&"Skeleton")
	max_health = 80
	move_speed = 3.8
	attack_damage = 15
	attack_range = 1.8
	attack_cooldown = 1.1
	vision_range = 12.0
	vision_angle_deg = 85.0
	super._ready()
