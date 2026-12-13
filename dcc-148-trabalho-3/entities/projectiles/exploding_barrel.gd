class_name Barrel
extends RigidBody3D
## Lançado por take_hit. Explode ao bater em algo (que não seja o chão) ou após o pavio.
## Dano: 6d6 em área de 6 m, aplicado via hurtboxes (camadas 6 e 8).

signal exploded(at: Vector3, radius: float, damage: float)

const BlastScene := preload("res://addons/emberset/effects/explosion/ground_blast_fire.tscn")

@export_group("Lançamento")
@export var hit_speed := 16.0
@export var lift := 0.35

@export_group("Explosão")
@export var fuse_time := 2.0          ## segundos entre o lançamento e a explosão
@export var arm_delay := 0.12         ## ignora contatos logo após o golpe (o próprio jogador)
@export var floor_normal_y := 0.7     ## contato com normal.y acima disso conta como chão
@export var radius := 6.0
@export var damage_instances := 6
@export var damage_per_instance := 6
@export var blast_size := 1.0         ## propriedade "size" do efeito
@export var blast_offset := Vector3(0.0, -0.5, 0.0)   ## leva o efeito até o chão
@export var blast_pushes_bodies := 12.0               ## velocidade dada a RigidBody3D próximos
@export_flags_3d_physics var hurtbox_mask := (1 << 5) | (1 << 7)   ## camadas 6 (player) e 8 (mobs)
@export_flags_3d_physics var push_mask := 0xFFFFFFFF               ## corpos que a explosão empurra

@onready var hurtbox: HurtBox = $HurtBox

var _armed := false
var _exploded := false
var _armed_at := 0.0


func _ready() -> void:
	hurtbox.body = self


func take_hit(_damage: float, from: Vector3) -> void:
	if _exploded:
		return
	var dir := global_position - from
	dir.y = 0.0
	dir = (dir.normalized() + Vector3.UP * lift).normalized()
	apply_impulse(dir * hit_speed * mass, Vector3.UP * 0.4)
	_arm()


func take_damage(amount: float, source: Node = null) -> void:
	var origin := (source as Node3D).global_position if source is Node3D \
			else global_position + Vector3.BACK
	take_hit(amount, origin)


func _arm() -> void:
	if _armed:
		return
	_armed = true
	_armed_at = Time.get_ticks_msec() / 1000.0
	get_tree().create_timer(fuse_time).timeout.connect(_explode)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _armed or _exploded:
		return
	if Time.get_ticks_msec() / 1000.0 - _armed_at < arm_delay:
		return
	for i in state.get_contact_count():
		if absf(state.get_contact_local_normal(i).y) > floor_normal_y:
			continue                      # chão (ou teto): não explode
		var other := state.get_contact_collider_object(i) as Node
		if other and other.is_in_group("Player"):
			continue
		_explode.call_deferred()          # não instancie nada dentro do callback de física
		return


func _explode() -> void:
	if _exploded:
		return
	_exploded = true

	var fx := BlastScene.instantiate()
	fx.auto_free = true
	fx.size = blast_size                  # antes de entrar na árvore
	get_parent().add_child(fx)            # o barril vai sumir, então o efeito não pode ser filho dele
	fx.global_position = global_position + blast_offset

	_apply_damage()
	exploded.emit(global_position, radius, damage_instances * (damage_per_instance + 1) / 2.0)
	queue_free()


func _apply_damage() -> void:
	var world := get_world_3d()
	var ex: Array[RID] = [get_rid()]

	# 1. dano (6d6) em quem tem hurtbox na área
	DamageApplier.apply_area(world, global_position, radius,
		damage_instances, damage_per_instance, hurtbox_mask, self, ex)

	# 2. física: lança outros barris e empurra corpos rígidos
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), global_position)
	q.collision_mask = push_mask
	q.collide_with_areas = false
	q.exclude = ex
	var seen := {}
	for hit in world.direct_space_state.intersect_shape(q, 64):
		var body := hit.collider as Node3D
		if body == null or seen.has(body):
			continue
		seen[body] = true
		if body is Barrel:
			(body as Barrel).take_hit(0.0, global_position)   # reação em cadeia
		elif body is RigidBody3D:
			var dir := (body.global_position - global_position).normalized()
			(body as RigidBody3D).apply_central_impulse(dir * blast_pushes_bodies * body.mass)
