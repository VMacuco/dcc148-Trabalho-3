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
@onready var body_sprite: AnimatedSprite3D = $AnimatedSprite3D

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var camera_local := to_local(camera.global_position)
	if Vector2(camera_local.x, camera_local.z).length_squared() < 0.0001:
		return
	var angle := rad_to_deg(atan2(camera_local.x, -camera_local.z))
	var sector := posmod(roundi(angle / 45.0), 8)
	var anim := StringName("idle_simple_%03d" % (sector * 45))
	if body_sprite.animation != anim or not body_sprite.is_playing():
		body_sprite.play(anim)