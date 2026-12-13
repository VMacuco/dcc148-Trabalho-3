class_name Door
extends Node3D
## Só abre pelo lado definido em DungeonGenerator.DOOR_OPENS_FROM_NEGATIVE_Z.
## Aberta, permanece aberta e passa nos dois sentidos. Só o Player fecha.

signal opened
signal closed

const LINK_LAYERS_CLOSED := DungeonGenerator.DOOR_NAV_LAYER
const LINK_LAYERS_OPEN := 1 | DungeonGenerator.DOOR_NAV_LAYER
const INTERACT_ACTION := &"Interação"   # nome da ação no Mapa de Entrada
const PLAYER_GROUP := &"Player"
const NEAR_GROUP := &"door_near_player"

@export_flags_3d_physics var player_mask := 2                # camada física do Player
@export_flags_3d_physics var character_mask := 0xFFFFFFFF    # camadas do Player e dos mobs
@export var interact_radius := 2.5
@export var prompt_height := 1.6
@export var doorway_size := Vector3(3.0, 2.2, 1.6)           # zona que impede fechar
@export var open_angle := 100.0                              # inverta o sinal se abrir para o lado errado
@export var open_time := 0.5

@onready var door_body: Node3D = $Body


var is_open := false
var _player: Node3D
var _prompt: Label3D
var _tween: Tween


func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)
	_build_sensors.call_deferred()   # o NavLink é criado pelo gerador logo após a instância


# ---------- regras ----------
func _opener_sign() -> float:
	return -1.0 if DungeonGenerator.DOOR_OPENS_FROM_NEGATIVE_Z else 1.0


## Centro real do vão. O NavLink fica no centro da aresta, já sem a correção de pivô.
func _center() -> Vector3:
	var link := get_node_or_null("NavLink") as Node3D
	return link.global_position if link else global_position


func can_open_from(world_pos: Vector3) -> bool:
	return _opener_sign() * global_basis.z.dot(world_pos - _center()) > 0.0


## Retorna true se a porta mudou de estado. Mobs só abrem; só o Player fecha.
func interact(by: Node3D) -> bool:
	if not can_open_from(by.global_position):
		return false
	if is_open:
		if not by.is_in_group(PLAYER_GROUP) or _doorway_occupied():
			return false
		set_open(false)
	else:
		set_open(true)
	return true


func set_open(value: bool) -> void:
	if is_open == value:
		return
	is_open = value
	_play_animation(value)
	_update_nav_link()
	if value:
		opened.emit()
	else:
		closed.emit()


func _update_nav_link() -> void:
	var link := get_node_or_null("NavLink") as NavigationLink3D
	if link == null:
		return
	link.bidirectional = is_open
	link.navigation_layers = LINK_LAYERS_OPEN if is_open else LINK_LAYERS_CLOSED


func _play_animation(value: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(door_body, "rotation_degrees:y",
		open_angle if value else 0.0, open_time)


## Impede fechar com alguém no vão (ou no arco de giro da porta).
func _doorway_occupied() -> bool:
	var box := BoxShape3D.new()
	box.size = doorway_size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(global_basis, _center() + Vector3.UP * doorway_size.y * 0.5)
	q.collision_mask = character_mask
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 32):
		var c := hit.collider as Node
		if c and (c.is_in_group(PLAYER_GROUP) or c.is_in_group("Skeleton")):
			return true
	return false


# ---------- detecção e aviso ----------
func _build_sensors() -> void:
	var center := to_local(_center())

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = player_mask
	area.monitorable = false
	area.position = center
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = interact_radius
	cs.shape = sphere
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.pixel_size = 0.004
	_prompt.font_size = 48
	_prompt.outline_size = 12
	_prompt.position = center + Vector3.UP * prompt_height
	_prompt.visible = false
	add_child(_prompt)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(PLAYER_GROUP):
		return
	_player = body
	add_to_group(NEAR_GROUP)
	set_process(true)
	set_process_unhandled_input(true)


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	_player = null
	remove_from_group(NEAR_GROUP)
	_prompt.hide()
	set_process(false)
	set_process_unhandled_input(false)


func _process(_delta: float) -> void:
	var show := _player != null and can_open_from(_player.global_position) and _is_focus()
	if show:
		_prompt.text = "[%s] %s" % [_key_name(), "Fechar" if is_open else "Abrir"]
	_prompt.visible = show


func _unhandled_input(event: InputEvent) -> void:
	if _prompt.visible and event.is_action_pressed(INTERACT_ACTION):
		interact(_player)
		get_viewport().set_input_as_handled()


## Entre portas próximas, só a mais perto do Player (e do lado certo) responde.
func _is_focus() -> bool:
	var best: Door = self
	var best_d := _center().distance_squared_to(_player.global_position)
	for d: Door in get_tree().get_nodes_in_group(NEAR_GROUP):
		if not d.can_open_from(_player.global_position):
			continue
		var dist := d._center().distance_squared_to(_player.global_position)
		if dist < best_d:
			best = d
			best_d = dist
	return best == self


func _key_name() -> String:
	for e in InputMap.action_get_events(INTERACT_ACTION):
		return e.as_text().get_slice(" (", 0)   # "E (Physical)" -> "E"
	return "?"
