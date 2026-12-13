class_name HitBox
extends Area3D
## Zona de dano genérica. Ao tocar uma HurtBox, chama DamageApplier.apply().
## Rolagem = instances d max_per_instance + bonus (ex.: 1d8+5).

@export var instances := 1             ## quantidade de dados
@export var max_per_instance := 6      ## lados de cada dado (6 = d6)
@export var bonus := 0                 ## valor fixo somado à rolagem
@export var owner_body: Node3D         ## quem causa o dano (source)

var _already_hit: Array[Node] = []     # um golpe não acerta o mesmo alvo duas vezes


func _ready() -> void:
	monitoring = false
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func start_attack() -> void:
	_already_hit.clear()
	monitoring = true


func end_attack() -> void:
	monitoring = false


func _on_area_entered(area: Area3D) -> void:      # hurtbox
	var target := area.get("body") as Node
	if target == null or target in _already_hit:
		return
	_already_hit.append(target)
	DamageApplier.apply(target, instances, max_per_instance, true, owner_body, bonus)


func _on_body_entered(body: Node3D) -> void:      # interativos (camada 3): barril etc.
	if body.has_method("take_hit"):
		body.take_hit(0.0, global_position)
