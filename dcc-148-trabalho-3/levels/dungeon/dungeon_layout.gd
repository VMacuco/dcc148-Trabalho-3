class_name DungeonLayout
extends RefCounted
## Gera o layout em unidades de grid. Não instancia nada.

const INF_DIST := 1 << 30
const EDGE_OPEN := 0
const EDGE_WALL := 1
const EDGE_DOOR := 2
const DIRS := {
	1: Vector2i(0, -1),  # N (-Z)
	2: Vector2i(1, 0),   # E (+X)
	4: Vector2i(0, 1),   # S (+Z)
	8: Vector2i(-1, 0),  # W (-X)
}


class Leaf:
	var rect: Rect2i
	var left: Leaf
	var right: Leaf
	var id := -1

	func _init(r: Rect2i) -> void:
		rect = r

	func is_leaf() -> bool:
		return left == null

	func can_split(min_size: int) -> bool:
		return rect.size.x >= min_size * 2 or rect.size.y >= min_size * 2

	func split(min_size: int, rng: RandomNumberGenerator) -> void:
		var can_h := rect.size.y >= min_size * 2
		var can_v := rect.size.x >= min_size * 2
		var horizontal := can_h
		if can_h and can_v:
			horizontal = rect.size.y > rect.size.x
		if horizontal:
			var cut := rng.randi_range(min_size, rect.size.y - min_size)
			left = Leaf.new(Rect2i(rect.position, Vector2i(rect.size.x, cut)))
			right = Leaf.new(Rect2i(rect.position + Vector2i(0, cut), Vector2i(rect.size.x, rect.size.y - cut)))
		else:
			var cut := rng.randi_range(min_size, rect.size.x - min_size)
			left = Leaf.new(Rect2i(rect.position, Vector2i(cut, rect.size.y)))
			right = Leaf.new(Rect2i(rect.position + Vector2i(cut, 0), Vector2i(rect.size.x - cut, rect.size.y)))

	func random_leaf(rng: RandomNumberGenerator) -> Leaf:
		if is_leaf():
			return self
		return (left if rng.randf() < 0.5 else right).random_leaf(rng)


var rng := RandomNumberGenerator.new()
var area := Vector2i.ZERO
var leaves: Array[Leaf] = []
var room_data: Array[RoomData] = []
var room_rects: Array[Rect2i] = []
var edges: Array[Vector2i] = []            # pares de ids de sala
var cells: Dictionary = {}                 # Vector2i -> máscara de conexões (corredor)
var spawn_id := -1
var exit_id := -1

var door_used: Array[Dictionary] = []      # por sala: slot local (Vector3i) -> true
var door_edges: Dictionary = {}            # Vector3i(célula global, lado) -> true
var room_of: Dictionary = {}               # Vector2i -> id da sala
var wall_edges: Array[Vector3i] = []       # (célula, lado 2 ou 4)
var door_edge_list: Array[Vector3i] = []

var _tree_edges := 0


func generate(cfg: DungeonConfig, seed_value: int) -> bool:
	rng.seed = seed_value
	area = cfg.area
	if cfg.spawn_room == null or cfg.exit_room == null or cfg.min_rooms < 2:
		return false

	# 1. BSP até atingir o número alvo de salas
	var root := Leaf.new(Rect2i(Vector2i.ZERO, cfg.area))
	leaves.clear()
	leaves.append(root)
	var target := rng.randi_range(cfg.min_rooms, cfg.max_rooms)
	while leaves.size() < target:
		var splittable := leaves.filter(func(l: Leaf) -> bool: return l.can_split(cfg.min_leaf))
		if splittable.is_empty():
			break
		var leaf: Leaf = splittable[rng.randi_range(0, splittable.size() - 1)]
		leaf.split(cfg.min_leaf, rng)
		leaves.erase(leaf)
		leaves.append(leaf.left)
		leaves.append(leaf.right)
	if leaves.size() < cfg.min_rooms:
		return false
	for i in leaves.size():
		leaves[i].id = i

	# 2. grafo de salas
	_link_siblings(root)
	_tree_edges = edges.size()
	_add_loops(cfg.extra_loops)

	# 3. spawn/saída via Dijkstra, depois salas e corredores
	if not _pick_spawn_exit(cfg):
		return false
	if not _assign_rooms(cfg):
		return false
	if not _carve_corridors():
		return false
	_build_edges()
	return _validate()


# ---------- grafo ----------
func _link_siblings(node: Leaf) -> void:
	if node.is_leaf():
		return
	_link_siblings(node.left)
	_link_siblings(node.right)
	_add_edge(node.left.random_leaf(rng).id, node.right.random_leaf(rng).id)


func _add_edge(a: int, b: int) -> void:
	if a == b:
		return
	var e := Vector2i(mini(a, b), maxi(a, b))
	if not edges.has(e):
		edges.append(e)


func _add_loops(count: int) -> void:
	for _i in count:
		var a := rng.randi_range(0, leaves.size() - 1)
		var best := -1
		var best_d := INF_DIST
		for b in leaves.size():
			if b == a or edges.has(Vector2i(mini(a, b), maxi(a, b))):
				continue
			var d := _dist_est(a, b)
			if d < best_d:
				best_d = d
				best = b
		if best != -1:
			_add_edge(a, best)


func _center(i: int) -> Vector2i:
	return leaves[i].rect.get_center()


func _dist_est(a: int, b: int) -> int:
	var d := _center(a) - _center(b)
	return absi(d.x) + absi(d.y)


# ---------- Dijkstra ----------
func _dijkstra(start: int) -> PackedInt32Array:
	var n := leaves.size()
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(INF_DIST)
	var done := PackedByteArray()
	done.resize(n)
	dist[start] = 0
	for _i in n:
		var u := -1
		for v in n:
			if done[v] == 0 and (u == -1 or dist[v] < dist[u]):
				u = v
		if u == -1 or dist[u] == INF_DIST:
			break
		done[u] = 1
		for e in edges:
			if e.x != u and e.y != u:
				continue
			var v := e.y if e.x == u else e.x
			var nd := dist[u] + _dist_est(u, v)
			if nd < dist[v]:
				dist[v] = nd
	return dist


func _pick_spawn_exit(cfg: DungeonConfig) -> bool:
	var need := Vector2i(
		maxi(cfg.spawn_room.size.x, cfg.exit_room.size.x),
		maxi(cfg.spawn_room.size.y, cfg.exit_room.size.y)) + Vector2i.ONE * cfg.margin * 2
	var cands: Array[int] = []
	for l in leaves:
		if l.rect.size.x >= need.x and l.rect.size.y >= need.y:
			cands.append(l.id)
	if cands.size() < 2:
		return false
	var best := 0
	for a in cands:
		var dist := _dijkstra(a)
		for b in cands:
			if b != a and dist[b] < INF_DIST and dist[b] > best:
				best = dist[b]
				spawn_id = a
				exit_id = b
	return spawn_id != -1


# ---------- salas ----------
func _assign_rooms(cfg: DungeonConfig) -> bool:
	room_data.resize(leaves.size())
	room_rects.resize(leaves.size())
	door_used.clear()
	var used := {}
	for l in leaves:
		door_used.append({})
		var data: RoomData
		if l.id == spawn_id:
			data = cfg.spawn_room
		elif l.id == exit_id:
			data = cfg.exit_room
		else:
			data = _pick_fitting(cfg, l.rect.size, used)
		if data == null:
			return false
		used[data] = used.get(data, 0) + 1
		room_data[l.id] = data
		var free := l.rect.size - data.size - Vector2i.ONE * cfg.margin * 2
		var off := Vector2i(rng.randi_range(0, free.x), rng.randi_range(0, free.y))
		room_rects[l.id] = Rect2i(l.rect.position + Vector2i.ONE * cfg.margin + off, data.size)
	return true


func _pick_fitting(cfg: DungeonConfig, space: Vector2i, used: Dictionary) -> RoomData:
	var avail := space - Vector2i.ONE * cfg.margin * 2
	var options: Array[RoomData] = []
	var total := 0.0
	for r in cfg.room_pool:
		if r.size.x <= avail.x and r.size.y <= avail.y and used.get(r, 0) < r.max_count:
			options.append(r)
			total += r.weight
	if options.is_empty():
		return null
	var roll := rng.randf() * total
	for r in options:
		roll -= r.weight
		if roll <= 0.0:
			return r
	return options.back()


# ---------- corredores ----------
func _carve_corridors() -> bool:
	for i in edges.size():
		var ok := _connect(edges[i].x, edges[i].y)
		if not ok and i < _tree_edges:
			return false   # conexão obrigatória falhou: o gerador tenta outra seed
	return true


func _free_slots(id: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for s in room_data[id].get_door_slots():
		if not door_used[id].has(s):
			out.append(s)
	return out


func _slot_out_cell(id: int, s: Vector3i) -> Vector2i:
	return room_rects[id].position + Vector2i(s.x, s.y) + DIRS[s.z]


func _register_door(id: int, s: Vector3i) -> void:
	var c := room_rects[id].position + Vector2i(s.x, s.y)
	door_edges[Vector3i(c.x, c.y, s.z)] = true
	door_used[id][s] = true


func _connect(a: int, b: int) -> bool:
	var best_len := INF_DIST
	var best: Array = []
	for sa in _free_slots(a):
		for sb in _free_slots(b):
			var from := _slot_out_cell(a, sa)
			var to := _slot_out_cell(b, sb)
			for horizontal_first in [true, false]:
				var candidate := _l_path(from, to, horizontal_first)
				if candidate.size() < best_len and _path_is_free(candidate):
					best_len = candidate.size()
					best = [candidate, sa, sb]
	if best.is_empty():
		return false
	var chosen_path: Array[Vector2i] = best[0]
	var door_a: Vector3i = best[1]
	var door_b: Vector3i = best[2]
	_commit(chosen_path, _opposite(door_a.z), _opposite(door_b.z))
	_register_door(a, door_a)
	_register_door(b, door_b)
	return true


func _opposite(s: int) -> int:
	return ((s << 2) | (s >> 2)) & 15


func _l_path(a: Vector2i, b: Vector2i, horizontal_first: bool) -> Array[Vector2i]:
	var path: Array[Vector2i] = [a]
	var p := a
	var corner := Vector2i(b.x, a.y) if horizontal_first else Vector2i(a.x, b.y)
	while p != corner:
		p += (corner - p).sign()
		path.append(p)
	while p != b:
		p += (b - p).sign()
		path.append(p)
	return path


func _path_is_free(path: Array[Vector2i]) -> bool:
	for c in path:
		for r in room_rects:
			if r.has_point(c):
				return false
	return true


func _commit(path: Array[Vector2i], bit_first: int, bit_last: int) -> void:
	for i in path.size():
		var c := path[i]
		var m: int = cells.get(c, 0)
		if i > 0:
			m |= int(DIRS.find_key(path[i - 1] - c))
		if i < path.size() - 1:
			m |= int(DIRS.find_key(path[i + 1] - c))
		cells[c] = m
	cells[path[0]] |= bit_first     # abre para a sala
	cells[path[-1]] |= bit_last


# ---------- arestas: parede / aberta / porta ----------
func _build_edges() -> void:
	room_of.clear()
	wall_edges.clear()
	door_edge_list.clear()
	for id in room_rects.size():
		var r := room_rects[id]
		for x in r.size.x:
			for y in r.size.y:
				room_of[r.position + Vector2i(x, y)] = id
	var seen := {}
	var all_cells: Array = room_of.keys() + cells.keys()
	for c: Vector2i in all_cells:
		for d in DIRS:
			var n: Vector2i = c + DIRS[d]
			var key := Vector3i(c.x, c.y, d) if (d == 2 or d == 4) \
				else Vector3i(n.x, n.y, _opposite(d))
			if seen.has(key):
				continue
			seen[key] = true
			match _edge_kind(c, d, n):
				EDGE_WALL: wall_edges.append(key)
				EDGE_DOOR: door_edge_list.append(key)


func _edge_kind(c: Vector2i, d: int, n: Vector2i) -> int:
	if room_of.has(c) and room_of.has(n) and room_of[c] == room_of[n]:
		return EDGE_OPEN
	if door_edges.has(Vector3i(c.x, c.y, d)) or door_edges.has(Vector3i(n.x, n.y, _opposite(d))):
		return EDGE_DOOR
	if cells.has(c) and cells.has(n) and (cells[c] & d) != 0:
		return EDGE_OPEN
	return EDGE_WALL


# ---------- debug ----------
func ascii_map() -> String:
	var lines := PackedStringArray()
	for y in area.y:
		var row := ""
		for x in area.x:
			var c := Vector2i(x, y)
			if room_of.has(c):
				var id: int = room_of[c]
				if id == spawn_id:
					row += "S"
				elif id == exit_id:
					row += "X"
				else:
					row += char(97 + id % 26)
			elif cells.has(c):
				row += "."
			else:
				row += " "
		lines.append(row)
	return "\n".join(lines)

#---------Valição-----------
func _validate() -> bool:
	# 1. toda porta tem exatamente uma sala de um lado e corredor do outro
	for key in door_edge_list:
		var a := Vector2i(key.x, key.y)
		var b = a + DIRS[key.z]
		if room_of.has(a) == room_of.has(b):
			push_warning("Porta %s sem sala de um dos lados." % [key])
			return false
		var outside = b if room_of.has(a) else a
		if not cells.has(outside):
			push_warning("Porta %s dá para o vazio (célula %s)." % [key, outside])
			return false

	# 2. todo corredor termina em outro corredor ou em uma porta
	for c: Vector2i in cells:
		for d in DIRS:
			if (cells[c] & d) == 0:
				continue
			var n: Vector2i = c + DIRS[d]
			if cells.has(n):
				continue
			var has_door := door_edges.has(Vector3i(c.x, c.y, d)) \
				or door_edges.has(Vector3i(n.x, n.y, _opposite(d)))
			if room_of.has(n) and has_door:
				continue
			push_warning("Corredor %s aberto para %s sem sala nem porta." % [c, n])
			return false
	return true
