extends CharacterBody3D

@onready var body_sprite: AnimatedSprite3D = $AnimatedSprite3D

func _process(delta: float) -> void:
	# Giro temporário para ver os oito ângulos durante o teste.
	rotate_y(deg_to_rad(45.0) * delta)
	
	# Pega a câmera ativa da sala de teste.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	# Descobre de que lado a câmera está, ignorando a altura.
	var camera_local := to_local(camera.global_position)
	if Vector2(camera_local.x, camera_local.z).length_squared() < 0.0001:
		return

	# Usa -Z como frente e escolhe o setor de 45 graus mais próximo.
	var angle := rad_to_deg(atan2(camera_local.x, -camera_local.z))
	var sector := posmod(roundi(angle / 45.0), 8)
	var anim := StringName("idle_simple_%03d" % (sector * 45))

	# Evita reiniciar a animação a cada quadro.
	if body_sprite.animation != anim or not body_sprite.is_playing():
		body_sprite.play(anim)
