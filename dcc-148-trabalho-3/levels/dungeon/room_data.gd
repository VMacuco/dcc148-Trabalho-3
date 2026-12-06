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


func get_door_slots() -> Array[Vector3i]:
	if not door_slots.is_empty():
		return door_slots
	var out: Array[Vector3i] = []
	for x in size.x:
		out.append(Vector3i(x, 0, 1))
		out.append(Vector3i(x, size.y - 1, 4))
	for y in size.y:
		out.append(Vector3i(0, y, 8))
		out.append(Vector3i(size.x - 1, y, 2))
	return out
