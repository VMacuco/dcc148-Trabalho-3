class_name Player
extends CharacterBody3D
## Movimento, ataque, bloqueio, bola de fogo, ruído e cooldowns.
## Estado (HP/MP/is_blocking) fica no autoload PlayerManager.

signal noise_emitted(probability: float, global_position: Vector3)

# --- Movimento ---
const WALK_SPEED := 5.0
const RUN_SPEED := 8.0
const CROUCH_SPEED := 2.5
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

# --- Espada: 1d8+5 ---
@export_group("Espada")
@export var sword_instances := 1
@export var sword_sides := 8
@export var sword_bonus := 5
@export var attack_cooldown := 0.6
@export var swing_time := 0.2
@export var recover_time := 0.25

@export_group("Magia")
@export var fireball_scene: PackedScene
@export var fireball_cost := 5.0
@export var fireball_cooldown := 1.0

var _attack_cd := 0.0
var _fireball_cd := 0.0
var _crouching := false
var _step_timer := 0.0
var _block_noise_sent := false
var _bob_time := 0.0
var _sword_tween: Tween
var _sword_rest_pos: Vector3

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _sword_pivot: Node3D = $Head/SwordPivot
@onready var _hitbox: HitBox = $Head/HitBox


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

	_update_block()
	_update_movement(delta)
#	_update_actions()
	_update_noise(delta)

	var target_y := CROUCH_HEAD_Y if _crouching else STAND_HEAD_Y
	_head.position.y = lerpf(_head.position.y, target_y, delta * 10.0)


func _process(delta: float) -> void:
	# Espada flutuando (idle). Só mexe em position.y; o golpe usa rotation.
	_bob_time += delta
	_sword_pivot.position.y = _sword_rest_pos.y + sin(_bob_time * 2.0) * 0.04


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

#func _update_actions() -> void:
	#if Input.is_action_just_pressed("attack"):
		#_try_attack()
	#if Input.is_action_just_pressed("fireball"):
		#_try_fireball()


func _update_block() -> void:
	var wants := Input.is_action_pressed("block")
	if wants and not PlayerManager.is_blocking:
		noise_emitted.emit(NOISE_BLOCK, global_position)
	PlayerManager.is_blocking = wants


func _try_attack() -> void:
	if _attack_cd > 0.0 or PlayerManager.is_blocking:
		return
	_attack_cd = attack_cooldown
	noise_emitted.emit(NOISE_ATTACK, global_position)

	_hitbox.start_attack()
	if _sword_tween:
		_sword_tween.kill()
	_sword_tween = create_tween()
	_sword_tween.tween_property(_sword_pivot, "rotation_degrees",
			Vector3(-70.0, 0.0, -60.0), swing_time).set_trans(Tween.TRANS_QUAD)
	_sword_tween.tween_callback(_hitbox.end_attack)
	_sword_tween.tween_property(_sword_pivot, "rotation_degrees",
			Vector3.ZERO, recover_time)


#func _try_fireball() -> void:
	#if _fireball_cd > 0.0 or fireball_scene == null:
		#return
	#if not PlayerManager.spend_mp(fireball_cost):
		#return
	#_fireball_cd = fireball_cooldown
	#noise_emitted.emit(NOISE_FIREBALL, global_position)
#
	#var fb := fireball_scene.instantiate() as Fireball
	#get_tree().current_scene.add_child(fb)
	#fb.global_position = _camera.global_position - _camera.global_basis.z * 1.0
	#fb.setup(-_camera.global_basis.z, self)


# ---------------------------------------------------------------- Ruído

func _update_noise(delta: float) -> void:
	var moving := is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.1
	if not moving:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	_step_timer = NOISE_STEP_INTERVAL
	var p := NOISE_WALK
	if _crouching:
		p = NOISE_CROUCH
	elif Input.is_action_pressed("run"):
		p = NOISE_RUN
	noise_emitted.emit(p, global_position)


# ---------------------------------------------------------------- Dano

## Chamado pelo DamageApplier (que já aplicou o bloqueio).
func take_damage(amount: float, _source: Node = null) -> void:
	PlayerManager.take_damage(amount)
	# TODO: flash de dano no HUD


func _on_died() -> void:
	velocity = Vector3.ZERO
	_hitbox.end_attack()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- Input

## Registra as ações via código, para não precisar configurar o InputMap à mão.
func _ensure_input_actions() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S,
		"move_left": KEY_A, "move_right": KEY_D,
		"run": KEY_SHIFT, "crouch": KEY_CTRL, "fireball": KEY_C,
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
