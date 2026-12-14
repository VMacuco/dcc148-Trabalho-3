class_name Player
extends CharacterBody3D
## Movimento, ataque, bloqueio, bola de fogo, ruído e cooldowns.
## Estado (HP/MP/is_blocking) fica no autoload PlayerManager.

signal noise_emitted(probability: float, global_position: Vector3)




#---Modo TODD HOWARD APPROVED
@export_group("Thu'um")
@export var shout_cost := 0.0
@export var shout_cooldown := 2.0
@export var shout_range := 16.0
@export var shout_angle := 50.0
@export var shout_force := 50.0
@export_flags_3d_physics var shout_mask := 1 | (1 << 2)
@export var shout_debug := false
@export var shout_dice := 2
@export var shout_sides := 6

var _shout_cd := 0.0

# --- Movimento ---
const WALK_SPEED := 4.0
const RUN_SPEED := 7.0
const CROUCH_SPEED := 1.5
const BLOCK_SPEED_MULT := 0.5
const GRAVITY := 20.0
const MOUSE_SENS := 0.003
const STAND_HEAD_Y := 2.0
const CROUCH_HEAD_Y := 1.3

# --- Ruído (seção 6.1 do doc) ---
const NOISE_ATTACK := 0.9
const NOISE_BLOCK := 0.4
const NOISE_FIREBALL := 1.0
const NOISE_WALK := 0.5
const NOISE_RUN := 0.7
const NOISE_CROUCH := 0.2
const NOISE_STEP_INTERVAL := 0.5

# --- Escudo ---
const SHIELD_FX := preload("res://addons/emberset/effects/shield/bubble_shock.tscn")
const BLOCK_RAISE_TIME := 0.2   ## segundos segurando o botão até o escudo ativar

# --- Espada: 1d8+5 ---
@export_group("Espada")
@export var sword_instances := 1
@export var sword_sides := 8
@export var sword_bonus := 5
@export var attack_cooldown := 0.6
@export var swing_time := 0.2
@export var recover_time := 0.25

@export_group("Escudo")
@export var shield_size := 1.8      ## tamanho da bolha
@export var shield_height := 1.2    ## altura do centro, a partir dos pés

@export_group("Magia")
@export var fireball_cost := 10.0
@export var fireball_cooldown := 1.0

var _attack_cd := 0.0
var _fireball_cd := 0.0
var _crouching := false
var _step_timer := 0.0
var _block_noise_sent := false
var _block_time := 0.0
var _shield                     ## efeito ativo (null = abaixado)
var _bob_time := 0.0
var _sword_tween: Tween
var _sword_rest_pos: Vector3

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _sword_pivot: Node3D = $Head/SwordPivot
@onready var _hitbox: HitBox = $Head/HitBox
@onready var _sounds: PlayerAudio = $Sounds


func _ready() -> void:
	add_to_group("Player")
	collision_layer = 2    # player
	collision_mask = 1     # world
	_ensure_input_actions()
	_sword_rest_pos = _sword_pivot.position
	_hitbox.owner_body = self
	_hitbox.instances = sword_instances
	_hitbox.max_per_instance = sword_sides
#	_hitbox.bonus = sword_bonus
	_hitbox.end_attack()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	PlayerManager.died.connect(_on_died)
	_create_crosshair()


func _unhandled_input(event: InputEvent) -> void:
	if PlayerManager.is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		_head.rotation.x = clampf(_head.rotation.x - event.relative.y * MOUSE_SENS,
				deg_to_rad(-80.0), deg_to_rad(80.0))
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("crouch"):
		_crouching = not _crouching


func _physics_process(delta: float) -> void:
	if PlayerManager.is_dead:
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	_fireball_cd = maxf(0.0, _fireball_cd - delta)
	_shout_cd = maxf(0.0, _shout_cd - delta)

	_update_block(delta)
	_update_movement(delta)
	_update_actions()
	_update_noise(delta)

	var target_y := CROUCH_HEAD_Y if _crouching else STAND_HEAD_Y
	_head.position.y = lerpf(_head.position.y, target_y, delta * 10.0)


func _process(delta: float) -> void:
	# Espada flutuando (idle). Só mexe em position.y; o golpe usa rotation.
	_bob_time += delta
	_sword_pivot.position.y = _sword_rest_pos.y + sin(_bob_time * 1.5) * 0.008


# ---------------------------------------------------------------- Movimento

func _update_movement(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()

	var speed := WALK_SPEED
	if _crouching:
		speed = CROUCH_SPEED
	elif Input.is_action_pressed("run"):
		speed = RUN_SPEED
	if PlayerManager.is_blocking:
		speed *= BLOCK_SPEED_MULT

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()


# ---------------------------------------------------------------- Ações

func _update_actions() -> void:
	if Input.is_action_just_pressed("attack"):
		_try_attack()
	if Input.is_action_just_pressed("fireball"):
		_try_fireball()
	if Input.is_action_just_pressed("shout"):
		_try_shout()


func _update_block(delta: float) -> void:
	# Sem PM para pagar um golpe, o escudo não sobe (e cai se já estiver ativo).
	var wants := Input.is_action_pressed("block") \
			and PlayerManager.MP >= DamageApplier.BLOCK_MP_COST
	_block_time = _block_time + delta if wants else 0.0
	var active := wants and _block_time >= BLOCK_RAISE_TIME

	if active and _shield == null:
		_raise_shield()
		noise_emitted.emit(NOISE_BLOCK, global_position)
	elif not active and _shield != null:
		_lower_shield()
	PlayerManager.is_blocking = active


func _raise_shield() -> void:
	_shield = SHIELD_FX.instantiate()
	_shield.size = shield_size          # antes do add_child
	_shield.auto_free = true            # se apaga sozinho depois do stop()
	_shield.position.y = shield_height
	add_child(_shield)
	_sounds.start_shield()


func _lower_shield() -> void:
	if _shield == null:
		return
	_shield.stop()
	_shield = null
	_sounds.stop_shield()


func _try_attack() -> void:
	if _attack_cd > 0.0 or PlayerManager.is_blocking:
		return
	_attack_cd = attack_cooldown
	noise_emitted.emit(NOISE_ATTACK, global_position)
	_sounds.play_attack()

	_hitbox.start_attack()
	if _sword_tween:
		_sword_tween.kill()
	_sword_tween = create_tween()
	_sword_tween.tween_property(_sword_pivot, "rotation_degrees",
			Vector3(-70.0, 0.0, -60.0), swing_time).set_trans(Tween.TRANS_QUAD)
	_sword_tween.tween_callback(_hitbox.end_attack)
	_sword_tween.tween_property(_sword_pivot, "rotation_degrees",
			Vector3.ZERO, recover_time)

func _try_shout() -> void:
	if shout_debug:
		print("[shout] 1 tentou | aprovado=", PlayerManager.is_todd_howard_approved,
				" cd=", snappedf(_shout_cd, 0.1), " bloqueando=", PlayerManager.is_blocking)
	if not PlayerManager.is_todd_howard_approved or _shout_cd > 0.0 or PlayerManager.is_blocking:
		return
	if shout_cost > 0.0 and not PlayerManager.spend_mp(shout_cost):
		return
	_shout_cd = shout_cooldown
	_sounds.play_shout()
	noise_emitted.emit(1.0, global_position)   # o grito acorda a masmorra toda

	var origin := _camera.global_position
	var forward := -_camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var shape := SphereShape3D.new()
	shape.radius = shout_range
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), origin)
	q.collision_mask = shout_mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	q.exclude = [get_rid()]

	var hits := get_world_3d().direct_space_state.intersect_shape(q, 512)
	if shout_debug:
		print("[shout] 2 colisões brutas: ", hits.size())

	var pushed := 0
	var seen := {}
	for hit in hits:
		var body := hit.collider as Node3D
		if body == null or seen.has(body):
			continue
		seen[body] = true

		# só o que pode ser empurrado (descarta paredes, pisos e portas)
		var is_rigid := body is RigidBody3D
		var has_kb := body.has_method("apply_knockback")
		if not (is_rigid or has_kb):
			continue
		if shout_debug:
			print("[shout] 3 candidato: ", body.name, " | ", body.get_class())

		var to := body.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist < 0.01:
			continue
		var angle := rad_to_deg(forward.angle_to(to / dist))
		if angle > shout_angle:
			if shout_debug:
				print("[shout]    fora do cone: ", snappedf(angle, 0.1), "° > ", shout_angle)
			continue

		var push := (to / dist + Vector3.UP * 0.25).normalized()
		var falloff := 1.0 - clampf(dist / shout_range, 0.0, 1.0) * 0.5

		if is_rigid:
			(body as RigidBody3D).apply_central_impulse(push * shout_force * falloff * body.mass)
			if body.has_method("take_hit"):
				body.take_hit(0.0, global_position)   # barril: também fica armado
		else:
			body.apply_knockback(push * shout_force * falloff)
			DamageApplier.apply(body, shout_dice, shout_sides, false, self)
		pushed += 1
		if shout_debug:
			print("[shout] 4 empurrou: ", body.name, " a ", snappedf(dist, 0.1), " m")

	if shout_debug:
		print("[shout] 5 total empurrados: ", pushed)


func _try_fireball() -> void:
	if _fireball_cd > 0.0 or PlayerManager.is_blocking:
		return
	if not PlayerManager.spend_mp(fireball_cost):
		return
	_fireball_cd = fireball_cooldown
	noise_emitted.emit(NOISE_FIREBALL, global_position)
	
	

	var forward := -_camera.global_basis.z
	var center := _camera.global_position + forward
	var origin := center \
			+ _camera.global_basis.x * 0.4 \
			- _camera.global_basis.y * 0.2

	# Parede à direita: sai do meio da tela.
	# A folga de 0.3 é o raio da bola (HIT_RADIUS).
	if _is_blocked(origin + _camera.global_basis.x * 0.3):
		origin = center
		# De cara na parede: sai da própria câmera para não atravessar.
		if _is_blocked(center):
			origin = _camera.global_position

	var fireball := Fireball.new()
	fireball.setup(origin, _aim_point() - origin, self)
	get_tree().current_scene.add_child(fireball)


## Há parede entre a câmera e esse ponto?
func _is_blocked(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			_camera.global_position, point, 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Ponto do mundo que está no centro da tela.
func _aim_point() -> Vector3:
	var from := _camera.global_position
	var forward := -_camera.global_basis.z
	var far := from + forward * 40.0
	var query := PhysicsRayQueryParameters3D.create(from, far, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# Alvo muito perto faria a bola sair de lado.
	if hit and from.distance_to(hit.position) > 2.0:
		return hit.position
	return far


func _create_crosshair() -> void:
	var layer := CanvasLayer.new()
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.8)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -2
	dot.offset_top = -2
	dot.offset_right = 2
	dot.offset_bottom = 2
	layer.add_child(dot)
	add_child(layer)


# ---------------------------------------------------------------- Ruído

func _update_noise(delta: float) -> void:
	var moving := is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.1
	if not moving:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer > 0.0:
		return

	var is_running := not _crouching and Input.is_action_pressed("run")
	_step_timer = NOISE_STEP_INTERVAL * 0.65 if is_running else NOISE_STEP_INTERVAL

	var p := NOISE_WALK
	if _crouching:
		p = NOISE_CROUCH
	elif is_running:
		p = NOISE_RUN

	if not _crouching:
		_sounds.play_step()
	noise_emitted.emit(p, global_position)
	

# ---------------------------------------------------------------- Dano

## Chamado pelo DamageApplier (que já aplicou o bloqueio).
func take_damage(amount: float, _source: Node = null) -> void:
	PlayerManager.take_damage(amount)
	# TODO: flash de dano no HUD


func _on_died() -> void:
	velocity = Vector3.ZERO
	_hitbox.end_attack()
	_lower_shield()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- Input

## Registra as ações via código, para não precisar configurar o InputMap à mão.
func _ensure_input_actions() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S,
		"move_left": KEY_A, "move_right": KEY_D,
		"run": KEY_SHIFT, "crouch": KEY_CTRL, "fireball": KEY_C, "shout": KEY_Z
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[action]
			InputMap.action_add_event(action, ev)
	var mouse := {"attack": MOUSE_BUTTON_LEFT, "block": MOUSE_BUTTON_RIGHT}
	for action: String in mouse:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventMouseButton.new()
			ev.button_index = mouse[action]
			InputMap.action_add_event(action, ev)
