class_name BTActPatrol
extends BTNode
## Faz o mob patrulhar ciclicamente os waypoints definidos.

func tick(actor: Node, bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if not mob or mob.patrol_points.is_empty():
		return Status.FAILURE

	var idx: int = bb.get("patrol_index", 0)
	var status := mob.move_towards(mob.patrol_points[idx])
	if status == Status.SUCCESS:
		bb["patrol_index"] = (idx + 1) % mob.patrol_points.size()
	return Status.RUNNING
