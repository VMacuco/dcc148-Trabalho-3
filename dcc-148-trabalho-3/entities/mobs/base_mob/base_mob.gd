class_name BaseMob
extends CharacterBody3D
## Classe base para NPCs inimigos com Behavior Tree, percepção e navegação 3D.

signal attacked
signal hurt(current_hp: int, max_hp: int)
signal died(mob: BaseMob)

const DOOR_NAV_LAYER := DungeonGenerator.DOOR_NAV_LAYER
const PLAYER_GROUP := &"Player"

@export_group("Stats")
@export var max_health := 100
@export var move_speed := 3.5
@export var attack_instances := 1
@export var attack_sides := 6
@export var attack_bonus := 0
@export var attack_range := 1.8
@export var attack_cooldown := 1.2
@export var attack_active_duration := 0.15
var _knockback := Vector3.ZERO

@export var hearing_range := 24.0
@export_group("Perception")
@export var vision_range := 20.0
@export_range(0.0, 180.0) var vision_angle_deg := 80.0
@export var eye_height := 1.65
@export var noise_timeout_ms := 5000
@export var vision_memory_ms := 1200

@export_group("Patrol")
@export var patrol_radius := 8.0
@export var patrol_min_radius := 2.5

@export_group("Audio")
@export var step_interval := 0.55

var is_alive := true
var current_health := 100
var patrol_points: Array[Vector3] = []

var _bb: Dictionary = {}
var _bt_root: BTNode
var _player: Node3D
var _can_attack := true
var _door_wait_until_ms := 0
var _stuck_time := 0.0
var _step_timer := 0.0

# Impede a árvore de comportamento de iniciar outra ação durante uma animação de ataque.
var attack_animation_active := false
var attack_hitbox_controlled_by_animation := false
# Permite pausar as decisões da IA sem desligar a física.
var behavior_enabled := true

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var hitbox: HitBox = $Hitbox
@onready var hurtbox: HurtBox = $Hurtbox
@onready var door_ray: RayCast3D = $RayCast3D
@onready var _cooldown_timer: Timer = $Timer
@onready var _footstep_audio: AudioStreamPlayer3D = get_node_or_null("Node3D/FootstepAudio")
@onready var _hurt_audio: AudioStreamPlayer3D = get_node_or_null("Node3D/HurtAudio")


func _ready() -> void:
	current_health = max_health

	_cooldown_timer.one_shot = true
	_cooldown_timer.wait_time = attack_cooldown
	_cooldown_timer.timeout.connect(_on_cooldown_timer_timeout)

	# Configura HitBox e HurtBox no padrão do projeto (DamageApplier)
	hitbox.owner_body = self
	hitbox.instances = attack_instances
	hitbox.max_per_instance = attack_sides
	hitbox.bonus = attack_bonus
	hitbox.end_attack()
	hurtbox.body = self

	# Configura camadas e avoidance do NavigationAgent3D
	nav_agent.set_navigation_layer_value(1, true)
	nav_agent.set_navigation_layer_value(DOOR_NAV_LAYER, true)
	nav_agent.path_desired_distance = 0.6
	nav_agent.target_desired_distance = 0.8
	nav_agent.avoidance_enabled = true
	nav_agent.radius = 0.3
	nav_agent.time_horizon_agents = 0.5
	nav_agent.max_neighbors = 4
	nav_agent.max_speed = move_speed
	nav_agent.link_reached.connect(_on_nav_link_reached)
	nav_agent.velocity_computed.connect(_on_nav_velocity_computed)

	if not patrol_points.is_empty():
		_bb["patrol_index"] = 0

	_build_behavior_tree()
	call_deferred("_connect_to_player")


func _physics_process(delta: float) -> void:
	if not is_alive:
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	if Time.get_ticks_msec() < _door_wait_until_ms:
		stop_movement()
		
		move_and_slide()
		return

	#if _bt_root:
		#_bt_root.tick(self, _bb)
		
	# Mantém o mob parado até a animação do golpe liberar suas ações.
	if attack_animation_active:
		stop_movement()
	#elif _bt_root:
	elif behavior_enabled and _bt_root: # Só roda a árvore quando a IA estiver liberada.
		_bt_root.tick(self, _bb)
		
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector3.ZERO, 60.0 * delta)
	move_and_slide()
	_update_footsteps(delta)


# --- Inicialização ---

func apply_knockback(v: Vector3) -> void:
	_knockback = v
	
	
func _connect_to_player() -> void:
	_player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	if _player and _player.has_signal("noise_emitted"):
		if not _player.noise_emitted.is_connected(_on_noise_emitted):
			_player.noise_emitted.connect(_on_noise_emitted)


func pick_random_patrol_point(max_attempts := 10) -> Vector3:
	var nav_map := nav_agent.get_navigation_map()
	if not nav_map.is_valid():
		return global_position

	var nav_layers := nav_agent.navigation_layers

	for _i in range(max_attempts):
		var angle := randf() * TAU
		var dist := randf_range(patrol_min_radius, patrol_radius)
		var candidate := global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)

		var nav_point := NavigationServer3D.map_get_closest_point(nav_map, candidate)
		if nav_point.distance_to(global_position) < patrol_min_radius * 0.8:
			continue

		var path := NavigationServer3D.map_get_path(nav_map, global_position, nav_point, true, nav_layers)
		if path.size() >= 2 and path[path.size() - 1].distance_to(nav_point) <= 1.0:
			return nav_point

	return global_position


func _build_behavior_tree() -> void:
	var root := BTSelector.new()

	var combat_seq := BTSequence.new()
	combat_seq.children = [
		BTPlayerVisible.new(),
		BTWithinAttackRange.new(),
		BTActAttackPlayer.new()
	]

	var chase_seq := BTSequence.new()
	chase_seq.children = [
		BTPlayerVisible.new(),
		BTActMoveToTarget.new("last_known_player_pos")
	]

	var investigate_seq := BTSequence.new()
	investigate_seq.children = [
		BTHasRecentNoise.new(),
		BTActMoveToTarget.new("last_noise_position")
	]

	var patrol_act := BTActPatrol.new()

	root.children = [combat_seq, chase_seq, investigate_seq, patrol_act]
	_bt_root = root


# --- Consultas para as Folhas da BT ---

func has_valid_player() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	return is_instance_valid(_player)


func get_distance_to_player() -> float:
	if not has_valid_player():
		return INF
	return global_position.distance_to(_player.global_position)


func is_player_visible() -> bool:
	if not has_valid_player():
		return false

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if dist > vision_range:
		return false

	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.001 and dist > 0.01:
		var angle := rad_to_deg(forward.normalized().angle_to(to_player.normalized()))
		if angle > vision_angle_deg * 0.5:
			return false

	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3.UP * eye_height
	var target := _player.global_position + Vector3.UP * eye_height
	var query := PhysicsRayQueryParameters3D.create(origin, target, 1)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)

	if hit.is_empty():
		_bb["last_known_player_pos"] = _player.global_position
		_bb["last_seen_time"] = Time.get_ticks_msec()
		return true

	if _bb.has("last_seen_time") and _bb.has("last_known_player_pos"):
		if Time.get_ticks_msec() - int(_bb["last_seen_time"]) <= vision_memory_ms:
			return true

	return false


func _on_noise_emitted(probability: float, noise_pos: Vector3) -> void:
	if not is_alive:
		return
	if global_position.distance_to(noise_pos) > hearing_range:
		return
	if randf() < probability:
		_bb["last_noise_position"] = noise_pos
		_bb["last_noise_time"] = Time.get_ticks_msec()


# --- Movimentação e Portas Unilaterais ---

func move_towards(target_pos: Vector3) -> BTNode.Status:
	if nav_agent.target_position.distance_squared_to(target_pos) > 0.16:
		nav_agent.target_position = target_pos
		_stuck_time = 0.0

	if nav_agent.is_navigation_finished():
		_stuck_time = 0.0
		stop_movement()
		return BTNode.Status.SUCCESS

	var next_pos := nav_agent.get_next_path_position()
	var dir := next_pos - global_position
	dir.y = 0.0

	if dir.length_squared() > 0.001:
		dir = dir.normalized()
		var desired_velocity := dir * move_speed
		if nav_agent.avoidance_enabled:
			nav_agent.set_velocity(desired_velocity)
		else:
			velocity.x = desired_velocity.x
			velocity.z = desired_velocity.z
		look_at(global_position + dir, Vector3.UP)

	if not _check_door_ahead():
		_stuck_time = 0.0
		_abort_current_target()
		return BTNode.Status.FAILURE

	if get_real_velocity().length_squared() < 0.05:
		_stuck_time += get_physics_process_delta_time()
		if _stuck_time >= 1.5:
			_stuck_time = 0.0
			_abort_current_target()
			return BTNode.Status.FAILURE
	else:
		_stuck_time = 0.0

	return BTNode.Status.RUNNING


func _on_nav_velocity_computed(safe_velocity: Vector3) -> void:
	if not is_alive or Time.get_ticks_msec() < _door_wait_until_ms:
		return
	velocity.x = safe_velocity.x
	velocity.z = safe_velocity.z


func stop_movement() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if is_instance_valid(nav_agent) and nav_agent.avoidance_enabled:
		nav_agent.set_velocity(Vector3.ZERO)


func face_player() -> void:
	if not has_valid_player():
		return
	var dir := _player.global_position - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		look_at(global_position + dir.normalized(), Vector3.UP)


func _try_pass_door(door: Door) -> bool:
	if door.is_open:
		return true
	if door.interact(self):
		_door_wait_until_ms = Time.get_ticks_msec() + int(door.open_time * 1000.0)
		stop_movement()
		return true
	return false


func _check_door_ahead() -> bool:
	if not is_instance_valid(door_ray) or not door_ray.is_colliding():
		return true

	var collider := door_ray.get_collider() as Node
	var door := _find_door_node(collider)
	if door:
		return _try_pass_door(door)
	return true


func _on_nav_link_reached(details: Dictionary) -> void:
	var link_owner := details.get("owner") as Node
	var door := _find_door_node(link_owner)
	if door and not _try_pass_door(door):
		_abort_current_target()


func _find_door_node(node: Node) -> Door:
	var current := node
	while is_instance_valid(current):
		if current is Door:
			return current as Door
		current = current.get_parent()
	return null


func _abort_current_target() -> void:
	_bb.erase("last_noise_position")
	_bb.erase("last_noise_time")
	_bb.erase("last_known_player_pos")
	_bb.erase("last_seen_time")
	stop_movement()
	nav_agent.target_position = global_position


# --- Combate e Dano ---

func perform_attack() -> void:
	if not _can_attack:
		return
	_can_attack = false
	_cooldown_timer.start()
	attacked.emit()

	# Mobs com golpe animado abrem e fecham a hitbox pelos quadros do sprite.
	if attack_hitbox_controlled_by_animation:
		return

	hitbox.start_attack()
	await get_tree().create_timer(attack_active_duration).timeout
	if is_instance_valid(hitbox):
		hitbox.end_attack()


func take_damage(amount: float, _source: Node = null) -> void:
	if not is_alive:
		return
	current_health = max(0, current_health - int(round(amount)))
	hurt.emit(current_health, max_health)
	if _hurt_audio:
		_hurt_audio.pitch_scale = randf_range(0.92, 1.08)
		_hurt_audio.play()
	if current_health == 0:
		_die()


func _die() -> void:
	is_alive = false
	stop_movement()
	hitbox.end_attack()
	hurtbox.set_deferred("monitorable", false)
	died.emit(self)
	#queue_free()
	_on_death_started() # Deixa cada mob decidir quando remover o próprio nó.


# Por padrão, os mobs continuam sumindo imediatamente.
func _on_death_started() -> void:
	queue_free()


func _on_cooldown_timer_timeout() -> void:
	_can_attack = true


# --- Áudio ---

func _update_footsteps(delta: float) -> void:
	if _footstep_audio == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < 0.2:
		_step_timer = 0.0
		return

	_step_timer -= delta
	if _step_timer <= 0.0:
		_footstep_audio.pitch_scale = randf_range(0.88, 1.12)
		_footstep_audio.play()
		_step_timer = step_interval * (0.7 if speed > 3.5 else 1.0)
