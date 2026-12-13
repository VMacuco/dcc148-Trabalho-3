class_name Skeleton
extends BaseMob
## Mob padrão: Esqueleto com 10 PV, ataque 1d8+5 e cooldown de 1,5s.

func _ready() -> void:
	add_to_group(&"Skeleton")
	max_health = 10
	move_speed = 3.8
	attack_instances = 1
	attack_sides = 8
	attack_bonus = 5
	attack_range = 1.8
	attack_cooldown = 1.5
	vision_range = 12.0
	vision_angle_deg = 85.0
	super._ready()
