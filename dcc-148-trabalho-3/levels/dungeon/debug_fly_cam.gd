extends Camera3D
## Câmera livre de debug, sem colisão. Remover quando o Player existir.

@export var generator: DungeonGenerator
@export var speed := 12.0
@export var fast_multiplier := 3.0
@export var mouse_sensitivity := 0.002

var _yaw := 0.0
var _pitch := 0.0


func _ready() -> void:
	current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if generator:
		generator.dungeon_generated.connect(_move_to_spawn)


func _move_to_spawn() -> void:
	var marker := generator.get_player_spawn()
	if marker:
		global_position = marker.global_position + Vector3(0.0, 2.0, 0.0)
		_yaw = marker.global_rotation.y
	else:
		# Sem marcador PlayerSpawn: usa o centro da sala de spawn
		var u := generator.config.unit_meters
		var r := generator.layout.room_rects[generator.layout.spawn_id]
		var c := (Vector2(r.position) + Vector2(r.size) * 0.5) * u
		global_position = Vector3(c.x, 2.0, c.y)
	_pitch = 0.0
	rotation = Vector3(_pitch, _yaw, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -1.5, 1.5)
		rotation = Vector3(_pitch, _yaw, 0.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE \
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		elif event.keycode == KEY_T and generator:
			var ceiling := generator.get_node_or_null("Ceiling") as Node3D
			if ceiling:
				ceiling.visible = not ceiling.visible


func _process(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= global_basis.z
	if Input.is_key_pressed(KEY_S): dir += global_basis.z
	if Input.is_key_pressed(KEY_A): dir -= global_basis.x
	if Input.is_key_pressed(KEY_D): dir += global_basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP
	if dir != Vector3.ZERO:
		var s := speed * (fast_multiplier if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		global_position += dir.normalized() * s * delta
