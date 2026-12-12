class_name HurtBox
extends Area3D
## Área que recebe dano. HitBox e DamageApplier.apply_area leem a propriedade `body`
## para descobrir quem é o dono (que precisa ter take_damage()).

@export var body: Node3D


func _ready() -> void:
	if body == null:
		body = get_parent() as Node3D
