class_name BTSequence
extends BTNode

var children: Array[BTNode] = []

func tick(actor: Node, bb: Dictionary) -> Status:
	for child in children:
		var status := child.tick(actor, bb)
		if status != Status.SUCCESS:
			return status
	return Status.SUCCESS
