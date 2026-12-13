class_name BTNode
extends RefCounted

## Estende RefCounted (subclasse de Object) em vez de Object puro para que a
## contagem de referências do Godot 4 libere automaticamente os nós da memória
## ao destruir o mob, evitando memory leaks sem precisar de free() manual.

enum Status { SUCCESS, FAILURE, RUNNING }

func tick(_actor: Node, _bb: Dictionary) -> Status:
	return Status.FAILURE
