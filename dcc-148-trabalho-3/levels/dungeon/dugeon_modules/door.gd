class_name Door
extends Node3D
## Só abre e fecha pelo lado -Z. Aberta, permanece aberta e passa nos dois sentidos.

@onready var door_body = $Body

signal opened
signal closed

const LINK_LAYERS_CLOSED := 2       # = DungeonGenerator.DOOR_NAV_LAYER
const LINK_LAYERS_OPEN := 1 | 2     # aberta: qualquer agente atravessa

var is_open := false


func can_open_from(world_pos: Vector3) -> bool:
	# lado -Z local; se o seu modelo abre pelo +Z, inverta o sinal
	return global_basis.z.dot(world_pos - global_position) < 0.0


func interact(by: Node3D) -> void:
	if not can_open_from(by.global_position):
		return                    # do lado errado não abre nem fecha
	set_open(not is_open)


func set_open(value: bool) -> void:
	if is_open == value:
		return
	is_open = value
	_play_animation(value)        # sua animação atual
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
	

func _play_animation(value: bool)->void:
	pass
