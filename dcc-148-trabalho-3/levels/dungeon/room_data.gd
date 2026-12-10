class_name RoomData
extends Resource
## Descreve uma sala prefab para o gerador.

@export var scene: PackedScene
@export var size := Vector2i(2, 2)          ## em células de 4 m (pegada do prefab)
@export var theme: StringName
@export var weight := 1.0
@export var max_count := 99
## (x, y, lado): lado 1=N, 2=E, 4=S, 8=W. Vazio = qualquer aresta do perímetro.
@export var door_slots: Array[Vector3i] = []
@export var origin_offset := Vector3.ZERO 

var _slots_cache: Array[Vector3i] = []
var _slots_ready := false


func is_valid_slot(s: Vector3i) -> bool:
	if s.x < 0 or s.y < 0 or s.x >= size.x or s.y >= size.y:
		return false
	match s.z:
		1: return s.y == 0
		2: return s.x == size.x - 1
		4: return s.y == size.y - 1
		8: return s.x == 0
	return false

func get_door_slots() -> Array[Vector3i]:
	if _slots_ready:
		return _slots_cache
	_slots_ready = true
	for s in door_slots:
		if is_valid_slot(s):
			_slots_cache.append(s)
		else:
			push_warning("RoomData %s: porta %s fora do perímetro (tamanho %s), ignorada."
				% [resource_path.get_file(), s, size])
	if _slots_cache.is_empty():
		if not door_slots.is_empty():
			push_warning("RoomData %s: nenhuma porta válida; usando todo o perímetro."
				% resource_path.get_file())
		for x in size.x:
			_slots_cache.append(Vector3i(x, 0, 1))
			_slots_cache.append(Vector3i(x, size.y - 1, 4))
		for y in size.y:
			_slots_cache.append(Vector3i(0, y, 8))
			_slots_cache.append(Vector3i(size.x - 1, y, 2))
	return _slots_cache
