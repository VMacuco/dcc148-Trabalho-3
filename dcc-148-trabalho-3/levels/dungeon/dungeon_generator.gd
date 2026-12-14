class_name DungeonGenerator
extends Node3D
## Instancia a dungeon a partir do DungeonLayout.

signal dungeon_generated

const MAX_ATTEMPTS := 100
const DOOR_BLOCK_THICKNESS := 0.4   # espessura do corte no navmesh (m)
const DOOR_LINK_DISTANCE := 2  # distância do link até o centro da porta (m)
const DOOR_NAV_LAYER := 2           # bit 2: só agentes que abrem portas usam
const DOOR_OPENS_FROM_NEGATIVE_Z := false   

@export var config: DungeonConfig
@export var seed_value := -1           ## -1 = aleatória
@export var generate_on_ready := true
@export var show_navmesh := false:
	set(v):
		show_navmesh = v
		_update_navmesh_debug()

@onready var _nav_region: NavigationRegion3D = $NavRegion
@onready var _shell: Node3D = $NavRegion/Shell
@onready var _rooms: Node3D = $NavRegion/Rooms
@onready var _ceiling: Node3D = $Ceiling
@onready var _doors: Node3D = $Doors

var layout: DungeonLayout
var _kit_rng := RandomNumberGenerator.new()
var used_seed := 0
var _room_nodes: Array[Node3D] = []
var _nav_debug: MeshInstance3D
var _placed_at := {}   # KitPiece -> posições já usadas

func _ready() -> void:
	MusicManager.play_dungeon()
	if generate_on_ready:
		generate(seed_value)


func generate(requested_seed: int = -1) -> void:
	_clear()
	await get_tree().process_frame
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
	print("Corredores (origem→destino, id n = letra 'a'+n; spawn=%d, saída=%d): %s"
		% [layout.spawn_id, layout.exit_id, layout.describe_edges()])

	_build()
	_nav_region.bake_navigation_mesh(true)
	await _nav_region.bake_finished
	_update_navmesh_debug()
	await get_tree().physics_frame
	_spawn_mobs()
	dungeon_generated.emit()



func get_player_spawn() -> Marker3D:
	if layout == null:
		return null
	return _room_nodes[layout.spawn_id].get_node_or_null("PlayerSpawn") as Marker3D


# ---------- construção ----------
func _build() -> void:
	_placed_at.clear()
	_report_kit()
	_kit_rng.seed = hash([used_seed, "kit"])
	var u := config.unit_meters

	# 1. piso e teto em cada célula ocupada (sala ou corredor)
	var tiles: Array = layout.room_of.keys() + layout.cells.keys()
	for c: Vector2i in tiles:
		var p := Vector3((c.x + 0.5) * u, 0.0, (c.y + 0.5) * u)
		_place(_pick(config.floor_pieces), _shell,
			Transform3D(Basis(), p + Vector3(0.0, -0.125, 0.0)))
		_place(_pick(config.ceiling_pieces), _ceiling,
			Transform3D(Basis(), p + Vector3(0.0, config.wall_height + 0.125, 0.0)))

	# 2. paredes nas arestas fechadas
	for key in layout.wall_edges:
		var t := _edge_transform(key)
		_place(_pick(config.wall_pieces, t.origin), _shell, _face_interior(key, t))

	# 3. arcos e portas nas arestas de porta
	for key in layout.door_edge_list:
		var t := _edge_transform(key)
		_place(_pick(config.arch_pieces), _shell, t)
		# gira a porta 180° quando o lado que abre deve ficar do outro lado da aresta
		var rotate_door: bool = layout.door_flip.get(key, false) != (not DOOR_OPENS_FROM_NEGATIVE_Z)
		var tdoor := t
		if rotate_door:
			tdoor = Transform3D(t.basis * Basis(Vector3.UP, PI), t.origin)
		var piece := _pick(config.door_pieces)
		var door := _place(piece, _doors, tdoor)
		if door:
			_add_door_nav(door, t, piece.offset)

	# 4. salas (props, luzes, marcadores)
	_room_nodes.clear()
	for id in layout.leaves.size():
		var data := layout.room_data[id]
		var rect := layout.room_rects[id]
		if data.scene == null:
			push_error("Sala %d sem cena: '%s' (spawn=%d, saída=%d)"
				% [id, data.resource_path, layout.spawn_id, layout.exit_id])
			_room_nodes.append(Node3D.new())
			_rooms.add_child(_room_nodes[id])
			continue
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


func _pick(pieces: Array[KitPiece], pos := Vector3.ZERO) -> KitPiece:
	if pieces.is_empty():
		return null
	var weights := PackedFloat32Array()
	for p in pieces:
		var valid: bool = p != null and p.scene != null and _has_space(p, pos)
		weights.append(p.weight if valid else 0.0)
	var i := _kit_rng.rand_weighted(weights)
	if i < 0:
		return null
	var piece := pieces[i]
	if piece.min_spacing > 0.0:
		if not _placed_at.has(piece):
			_placed_at[piece] = []
		_placed_at[piece].append(pos)
	return piece


func _has_space(piece: KitPiece, pos: Vector3) -> bool:
	if piece.min_spacing <= 0.0:
		return true
	for other: Vector3 in _placed_at.get(piece, []):
		if pos.distance_to(other) < piece.min_spacing:
			return false
	return true


func _place(piece: KitPiece, parent: Node3D, t: Transform3D) -> Node3D:
	if piece == null:
		return null
	var n := piece.scene.instantiate() as Node3D
	n.transform = Transform3D(t.basis, t.origin + t.basis * piece.offset)
	parent.add_child(n)
	return n


func _is_floor(c: Vector2i) -> bool:
	return layout.room_of.has(c) or layout.cells.has(c)


## Vira o +Z local da parede para o lado de dentro da dungeon.
func _face_interior(key: Vector3i, t: Transform3D) -> Transform3D:
	var a := Vector2i(key.x, key.y)
	var b := a + (Vector2i(0, 1) if key.z == 4 else Vector2i(1, 0))
	var flip := _is_floor(a) and not _is_floor(b)
	if _is_floor(a) and _is_floor(b):
		flip = _kit_rng.randf() < 0.5
	if flip:
		t.basis = t.basis * Basis(Vector3.UP, PI)
	return t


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


func _spawn_mobs() -> void:
	if config.mob_scene == null:
		return

	# 1. marcadores das salas comuns (sem spawn e sem saída)
	var candidates: Array = []   # [id, marker]
	for id in layout.leaves.size():
		if id == layout.spawn_id or id == layout.exit_id:
			continue
		var spawns := _room_nodes[id].get_node_or_null("MobSpawns")
		if spawns == null:
			continue
		for marker in spawns.get_children():
			candidates.append([id, marker])

	# embaralha com o rng do layout (mesma seed = mesma dungeon)
	for i in range(candidates.size() - 1, 0, -1):
		var j := layout.rng.randi_range(0, i)
		var tmp = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp

	var per_room := {}
	var total := 0
	var from_rooms := 0
	for c in candidates:
		if total >= config.mob_budget:
			break
		var id: int = c[0]
		if per_room.get(id, 0) >= config.max_mob_per_room:
			continue
		per_room[id] = per_room.get(id, 0) + 1
		var marker := c[1] as Marker3D
		var mob := config.mob_scene.instantiate() as Node3D
		marker.add_child(mob)
		mob.global_position = marker.global_position
		total += 1
		from_rooms += 1

	# 2. completa o orçamento com mobs nos corredores
	var corridor: Array = layout.cells.keys()
	for i in range(corridor.size() - 1, 0, -1):
		var j := layout.rng.randi_range(0, i)
		var tmp = corridor[i]
		corridor[i] = corridor[j]
		corridor[j] = tmp

	var map := _nav_region.get_navigation_map()
	var u := config.unit_meters
	var spawn_pos := _room_nodes[layout.spawn_id].global_position
	var used: Array[Vector3] = []
	var from_corridors := 0
	for c: Vector2i in corridor:
		if total >= config.mob_budget:
			break
		var p := Vector3((c.x + 0.5) * u, 0.0, (c.y + 0.5) * u)
		p = NavigationServer3D.map_get_closest_point(map, p)
		# longe do spawn do jogador
		if p.distance_to(spawn_pos) < config.corridor_min_spawn_distance:
			continue
		# longe dos outros mobs de corredor
		var too_close := false
		for q in used:
			if p.distance_to(q) < config.corridor_min_spacing:
				too_close = true
				break
		if too_close:
			continue
		var mob := config.mob_scene.instantiate() as Node3D
		_rooms.add_child(mob)
		mob.global_position = p
		used.append(p)
		total += 1
		from_corridors += 1

	print("Mobs: %d (salas %d + corredores %d) | orçamento %d | marcadores %d | células de corredor %d"
		% [total, from_rooms, from_corridors, config.mob_budget, candidates.size(), corridor.size()])


func _clear() -> void:
	layout = null
	_room_nodes.clear()
	for parent in [_shell, _rooms, _ceiling, _doors]:
		for child in parent.get_children():
			child.queue_free()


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
	var groups := [
		["piso", config.floor_pieces, false],
		["teto", config.ceiling_pieces, false],
		["parede", config.wall_pieces, true],
		["arco", config.arch_pieces, true],
		["porta", config.door_pieces, true],
	]
	for g in groups:
		for piece: KitPiece in g[1]:
			if piece == null or piece.scene == null:
				continue
			var root := piece.scene.instantiate() as Node3D
			add_child(root)
			var box := _bounds_of(root)
			var c := box.get_center()
			var y := -box.position.y if g[2] else -c.y
			print("[kit] %s %s: deslocamento sugerido = (%.3f, %.3f, %.3f)"
				% [g[0], piece.scene.resource_path.get_file(), -c.x, y, -c.z])
			root.queue_free()
	

func _update_navmesh_debug() -> void:
	if _nav_debug:
		_nav_debug.queue_free()
		_nav_debug = null
	if not show_navmesh or not is_inside_tree() or _nav_region == null:
		return
	var nm := _nav_region.navigation_mesh
	if nm == null or nm.get_polygon_count() == 0:
		return

	var verts := nm.get_vertices()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		for k in range(1, poly.size() - 1):
			st.add_vertex(verts[poly[0]])
			st.add_vertex(verts[poly[k]])
			st.add_vertex(verts[poly[k + 1]])

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.8, 1.0, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true

	_nav_debug = MeshInstance3D.new()
	_nav_debug.mesh = st.commit()
	_nav_debug.material_override = mat
	_nav_debug.position.y = 0.05
	_nav_region.add_child(_nav_debug)

func _add_door_nav(door: Node3D, t: Transform3D, door_offset: Vector3) -> void:
	var u := config.unit_meters
	var h := DOOR_BLOCK_THICKNESS * 0.5

	# corte no navmesh (entra no bake porque está sob o NavRegion)
	var block := NavigationObstacle3D.new()
	block.affect_navigation_mesh = true
	block.avoidance_enabled = false
	block.height = config.wall_height
	block.vertices = PackedVector3Array([
		Vector3(-u * 0.5, 0.0, -h), Vector3(u * 0.5, 0.0, -h),
		Vector3(u * 0.5, 0.0, h), Vector3(-u * 0.5, 0.0, h)])
	block.transform = t
	_shell.add_child(block)

	# link entre os dois lados, filho da porta
	var s := -1.0 if DOOR_OPENS_FROM_NEGATIVE_Z else 1.0
	var link := NavigationLink3D.new()
	link.name = "NavLink"
	link.bidirectional = false
	link.navigation_layers = DOOR_NAV_LAYER
	link.position = -door_offset         # desfaz a correção de pivô da porta
	link.start_position = Vector3(0.0, 0.0, s * DOOR_LINK_DISTANCE)
	link.end_position = Vector3(0.0, 0.0, -s * DOOR_LINK_DISTANCE)
	door.add_child(link)
