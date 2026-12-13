class_name Fireball
extends Node3D
## Projétil reto. Explode ao tocar um corpo (cenário ou mob) e causa dano em esfera.

const BOLT_FX := preload("res://addons/emberset/effects/magic/fire_bolt.tscn")
const BLAST_FX := preload("res://addons/emberset/effects/explosion/ground_blast_fire.tscn")
const EXPLOSION_SFX := preload("res://assets/audio/sfx/8_Atk_Magic_SFX/04_Fire_explosion_04_medium.wav")

const SPEED := 14.0
const LIFETIME := 3.0
const HIT_RADIUS := 0.3        ## "grossura" do projétil
const BLAST_RADIUS := 3.0
const DICE := 6                ## dano: 6d6
const SIDES := 6
const WORLD_MASK := 1          ## camada 1: cenário e corpo dos mobs
const MOB_HURTBOX_MASK := 128  ## camada 8: mob_hurtbox

var _source: CollisionObject3D
var _direction := Vector3.FORWARD
var _life := LIFETIME
var _cast := ShapeCast3D.new()


## Chamar ANTES de add_child().
func setup(origin: Vector3, direction: Vector3, source: CollisionObject3D) -> void:
	_direction = direction.normalized()
	_source = source
	transform = Transform3D(Basis.looking_at(_direction), origin)


func _ready() -> void:
	var shape := SphereShape3D.new()
	shape.radius = HIT_RADIUS
	_cast.shape = shape
	_cast.collision_mask = WORLD_MASK
	_cast.enabled = false      # só consultamos manualmente
	add_child(_cast)
	if _source:
		_cast.add_exception(_source)

	add_child(BOLT_FX.instantiate())


func _physics_process(delta: float) -> void:
	var step := SPEED * delta
	_cast.target_position = Vector3(0.0, 0.0, -step)
	_cast.force_shapecast_update()

	if _cast.is_colliding():
		# Guarda o ponto e a normal antes de mover a bola.
		var point := _cast.get_collision_point(0)
		var normal := _cast.get_collision_normal(0)
		global_position += _direction * step * _cast.get_closest_collision_safe_fraction()
		_explode(point, normal)
		return

	global_position += _direction * step
	_life -= delta
	if _life <= 0.0:
		_explode(global_position, Vector3.UP)


func _explode(point: Vector3, normal: Vector3) -> void:
	var source: Node = _source if is_instance_valid(_source) else null
	DamageApplier.apply_area(get_world_3d(), global_position, BLAST_RADIUS,
			DICE, SIDES, MOB_HURTBOX_MASK, source)
	_spawn_blast(point, normal)
	set_physics_process(false)
	queue_free()


## O "cima" do efeito aponta para fora da superfície atingida.
func _spawn_blast(point: Vector3, normal: Vector3) -> void:
	var fx = BLAST_FX.instantiate()
	fx.auto_free = true
	fx.transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), point)
	get_tree().current_scene.add_child(fx)

	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = EXPLOSION_SFX
	sfx.bus = &"SFX"
	sfx.pitch_scale = randf_range(0.92, 1.08)
	sfx.finished.connect(sfx.queue_free)
	get_tree().current_scene.add_child(sfx)
	sfx.global_position = point
	sfx.play()
