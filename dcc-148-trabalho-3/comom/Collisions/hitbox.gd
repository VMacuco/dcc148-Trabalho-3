class_name HitBox
extends Area3D


@export var instances := 1
@export var max_per_instance := 6      # 1d6
@export var owner_body: Node3D

var _already_hit: Array[Node] = []     # um golpe não acerta o mesmo alvo duas vezes

func start_attack() -> void:
	_already_hit.clear()
	monitoring = true

func end_attack() -> void:
	monitoring = false

func _ready() -> void:
	monitoring = false
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)

func _on_area_entered(area: Area3D) -> void:      # hurtbox
	var target := area.get("body") as Node
	if target == null or target in _already_hit:
		return
	_already_hit.append(target)
	DamageApplier.apply(target, instances, max_per_instance, true, owner_body)

func _on_body_entered(body: Node3D) -> void:      # interativos (camada 3): barril etc.
	if body.has_method("take_hit"):
		body.take_hit(0.0, global_position)
