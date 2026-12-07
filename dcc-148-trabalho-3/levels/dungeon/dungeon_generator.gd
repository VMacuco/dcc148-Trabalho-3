class_name DungeonGenerator
extends Node3D
## Instancia a dungeon a partir do DungeonLayout.

signal dungeon_generated

const MAX_ATTEMPTS := 50

@export var config: DungeonConfig
@export var seed_value := -1           ## -1 = aleatória
@export var generate_on_ready := true

@onready var _nav_region: NavigationRegion3D = $NavRegion
@onready var _shell: Node3D = $NavRegion/Shell
@onready var _rooms: Node3D = $NavRegion/Rooms
@onready var _ceiling: Node3D = $Ceiling
@onready var _doors: Node3D = $Doors

var layout: DungeonLayout
var used_seed := 0
var _room_nodes: Array[Node3D] = []

func _ready() -> void:
	if generate_on_ready:
		generate(seed_value)


func generate(requested_seed: int = -1) -> void:
	_clear()
	await get_tree().process_frame       # garante que os nós antigos já saíram
	var base := requested_seed if requested_seed >= 0 else randi()
	for attempt in MAX_ATTEMPTS:
		var candidate := DungeonLayout.new()
		if candidate.generate(config, base + attempt):
			layout = candidate
			used_seed = base + attempt
			break
	if layout == null:
		push_error("DungeonGenerator: não foi possível gerar (revise pool, area, min_leaf, margin).")
		return
	print("Seed: %d" % used_seed)
	print(layout.ascii_map())

	_build()
	_nav_region.bake_navigation_mesh(true)
	await _nav_region.bake_finished
	await get_tree().physics_frame
	for id in layout.leaves.size():
		if id != layout.spawn_id and id != layout.exit_id:
			_spawn_mobs(_room_nodes[id])
	dungeon_generated.emit()


func get_player_spawn() -> Marker3D:
	if layout == null:
		return null
	return _room_nodes[layout.spawn_id].get_node_or_null("PlayerSpawn") as Marker3D


# ---------- construção ----------
func _build() -> void:
	_report_kit()
	var u := config.unit_meters

	# 1. piso e teto em cada célula ocupada (sala ou corredor)
	var tiles: Array = layout.room_of.keys() + layout.cells.keys()
	for c: Vector2i in tiles:
		var p := Vector3((c.x + 0.5) * u, 0.0, (c.y + 0.5) * u)
		_place(config.floor_scene, _shell,
			Transform3D(Basis(), p + Vector3(0.0, -0.125, 0.0)), config.floor_offset)
		_place(config.ceiling_scene, _ceiling,
			Transform3D(Basis(), p + Vector3(0.0, config.wall_height + 0.125, 0.0)), config.ceiling_offset)

	# 2. paredes nas arestas fechadas
	for key in layout.wall_edges:
		_place(config.wall_scene, _shell, _edge_transform(key), config.wall_offset)

	# 3. arcos e portas nas arestas de porta
	for key in layout.door_edge_list:
		_place(config.arch_wall_scene, _shell, _edge_transform(key), config.arch_offset)
		_place(config.door_scene, _doors, _edge_transform(key), config.door_offset)

		# 4. salas (props, luzes, marcadores)
	_room_nodes.clear()
	for id in layout.leaves.size():
		var data := layout.room_data[id]
		var rect := layout.room_rects[id]
		var room := data.scene.instantiate() as Node3D
		_rooms.add_child(room)

		var guide_offset := Vector3.ZERO
		var guide := room.get_node_or_null("EditorGuide") as Node3D
		if guide:
			# caixa do guia no espaço local da sala
			var gb: AABB = room.global_transform.affine_inverse() * guide.global_transform * _bounds_of(guide)
			guide_offset = -Vector3(gb.position.x, 0.0, gb.position.z)
			if id == layout.spawn_id:
				print("[sala spawn] guia: pos=%s  size=%s" % [gb.position, gb.size])
			guide.free()
		else:
			push_warning("Sala %s sem nó EditorGuide." % data.scene.resource_path.get_file())

		room.position = Vector3(rect.position.x, 0.0, rect.position.y) * u + guide_offset + data.origin_offset
		_room_nodes.append(room)


func _place(scene: PackedScene, parent: Node3D, t: Transform3D, off := Vector3.ZERO) -> void:
	if scene == null:
		return
	var n := scene.instantiate() as Node3D
	n.transform = Transform3D(t.basis, t.origin + t.basis * off)
	parent.add_child(n)


func _edge_transform(key: Vector3i) -> Transform3D:
	var u := config.unit_meters
	var center := Vector2(key.x + 0.5, key.y + 0.5) * u
	var along_x := key.z == 4            # aresta Sul: parede corre ao longo de X
	if along_x:
		center.y += u * 0.5
	else:                                # aresta Leste: corre ao longo de Z
		center.x += u * 0.5
	var rot := Basis() if along_x else Basis(Vector3.UP, PI / 2.0)
	return Transform3D(rot, Vector3(center.x, 0.0, center.y))


func _spawn_mobs(room: Node3D) -> void:
	if config.mob_scene == null or not room.has_node("MobSpawns"):
		return
	for marker in room.get_node("MobSpawns").get_children():
		if layout.rng.randf() < config.spawn_chance:
			var mob := config.mob_scene.instantiate() as Node3D
			marker.add_child(mob)
			mob.global_position = marker.global_position


func _clear() -> void:
	layout = null
	_room_nodes.clear()
	for parent in [_shell, _rooms, _ceiling, _doors]:
		for child in parent.get_children():
			child.queue_free()


## TEMPORÁRIO para testar: Enter regenera com seed nova.
func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("ui_accept"):
		generate(-1)

func _bounds_of(node: Node3D) -> AABB:
	## Caixa envolvente das malhas, no espaço local do nó. O nó precisa estar na árvore.
	var box := AABB()
	var first := true
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var b: AABB = node.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func _report_kit() -> void:
	## Só imprime. Copie o "deslocamento sugerido" para o dungeon_config.tres.
	var pieces := [
		["piso", config.floor_scene, false],
		["teto", config.ceiling_scene, false],
		["parede", config.wall_scene, true],
		["arco", config.arch_wall_scene, true],
		["porta", config.door_scene, true],
	]
	for p in pieces:
		var scene := p[1] as PackedScene
		if scene == null:
			continue
		var root := scene.instantiate() as Node3D
		add_child(root)
		var box := _bounds_of(root)
		var c := box.get_center()
		var y := -box.position.y if p[2] else -c.y
		print("[kit] %s: pos=%s size=%s  ->  deslocamento sugerido = (%.3f, %.3f, %.3f)"
			% [p[0], box.position, box.size, -c.x, y, -c.z])
		root.queue_free()
