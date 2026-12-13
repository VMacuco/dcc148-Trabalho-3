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
@export var attack_damage := 15
@export var attack_range := 1.8
@export var attack_cooldown := 1.2
@export var attack_active_duration := 0.15

@export_group("Perception")
@export var vision_range := 12.0
@export_range(0.0, 180.0) var vision_angle_deg := 80.0
@export var eye_height := 1.65
@export var noise_timeout_ms := 5000
@export var vision_memory_ms := 1200

var is_alive := true
var current_health := 100
var patrol_points: Array[Vector3] = []

var _bb: Dictionary = {}
var _bt_root: BTNode
var _player: Node3D
var _can_attack := true

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var hitbox: Area3D = $Hitbox
@onready var hurtbox: Area3D = $Hurtbox
@onready var door_ray: RayCast3D = $DoorRayCast
@onready var _cooldown_timer: Timer = $AttackCooldownTimer


func _ready() -> void:
	current_health = max_health

	_cooldown_timer.one_shot = true
	_cooldown_timer.wait_time = attack_cooldown
	_cooldown_timer.timeout.connect(_on_cooldown_timer_timeout)

	hitbox.monitoring = false
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)

	# Configura camadas do NavigationAgent3D (1 = piso padrão, 2 = links de portas)
	nav_agent.set_navigation_layer_value(1, true)
	nav_agent.set_navigation_layer_value(DOOR_NAV_LAYER, true)
	nav_agent.path_desired_distance = 0.5
	nav_agent.target_desired_distance = 0.8
	nav_agent.link_reached.connect(_on_nav_link_reached)

	_setup_default_patrol()
	_build_behavior_tree()
	call_deferred("_connect_to_player")


func _physics_process(delta: float) -> void:
	if not is_alive:
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	if _bt_root:
		_bt_root.tick(self, _bb)

	move_and_slide()


# --- Inicialização ---

func _connect_to_player() -> void:
	_player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	if _player and _player.has_signal("noise_emitted"):
		if not _player.noise_emitted.is_connected(_on_noise_emitted):
			_player.noise_emitted.connect(_on_noise_emitted)


func _setup_default_patrol() -> void:
	if patrol_points.is_empty():
		patrol_points = [
			global_position,
			global_position + Vector3(2.5, 0.0, 0.0)
		]
	_bb["patrol_index"] = 0


func _build_behavior_tree() -> void:
	# Prioridade: Combate -> Perseguição -> Investigação -> Patrulha (Seção 7.1)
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

	# Verifica ângulo do cone de visão (-Z é a frente no Godot)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.001 and dist > 0.01:
		var angle := rad_to_deg(forward.normalized().angle_to(to_player.normalized()))
		if angle > vision_angle_deg * 0.5:
			return false

	# Raycast na camada 1 (world) para checar se há parede ou porta fechada bloqueando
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

	# Memória curta: evita o comportamento "piscar" se o player cruzar uma quina por 1s
	if _bb.has("last_seen_time") and _bb.has("last_known_player_pos"):
		if Time.get_ticks_msec() - int(_bb["last_seen_time"]) <= vision_memory_ms:
			return true

	return false


func _on_noise_emitted(probability: float, noise_pos: Vector3) -> void:
	if not is_alive:
		return
	if randf() < probability:
		_bb["last_noise_position"] = noise_pos
		_bb["last_noise_time"] = Time.get_ticks_msec()


# --- Movimentação e Portas Unilaterais ---

func move_towards(target_pos: Vector3) -> BTNode.Status:
	nav_agent.target_position = target_pos

	if nav_agent.is_navigation_finished():
		stop_movement()
		return BTNode.Status.SUCCESS

	var next_pos := nav_agent.get_next_path_position()
	var dir := next_pos - global_position
	dir.y = 0.0

	if dir.length_squared() > 0.001:
		dir = dir.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		look_at(global_position + dir, Vector3.UP)

	# Checa se há uma porta fechada logo à frente pelo RayCast3D
	if not _check_door_ahead():
		# Porta fechada pelo lado bloqueado: aborta o alvo atual para não ficar preso
		_abort_current_target()
		return BTNode.Status.FAILURE

	return BTNode.Status.RUNNING


func stop_movement() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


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
	return door.interact(self)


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

	hitbox.monitoring = true
	await get_tree().create_timer(attack_active_duration).timeout
	if is_instance_valid(hitbox):
		hitbox.monitoring = false


func take_damage(amount: int) -> void:
	if not is_alive:
		return
	current_health = max(0, current_health - amount)
	hurt.emit(current_health, max_health)
	if current_health == 0:
		_die()


func _die() -> void:
	is_alive = false
	stop_movement()
	hitbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	died.emit(self)
	queue_free()


func _on_cooldown_timer_timeout() -> void:
	_can_attack = true


func _on_hitbox_area_entered(area: Area3D) -> void:
	var target := area.get_parent()
	if target and target.has_method("take_damage"):
		target.take_damage(attack_damage)


func _on_hurtbox_area_entered(area: Area3D) -> void:
	var damage := 25
	if area.has_meta("damage"):
		damage = int(area.get_meta("damage"))
	elif "damage" in area:
		damage = int(area.damage)
	take_damage(damage)
