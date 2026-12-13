class_name BTSelector
extends BTNode

var children: Array[BTNode] = []

func tick(actor: Node, bb: Dictionary) -> Status:
	for child in children:
		var status := child.tick(actor, bb)
		if status != Status.FAILURE:
			return status
	return Status.FAILURE
