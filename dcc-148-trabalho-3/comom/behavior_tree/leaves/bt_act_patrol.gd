class_name BTActPatrol
extends BTNode
## Faz o mob patrulhar sorteando pontos alcançáveis em um raio ao redor da posição atual.


func tick(actor: Node, bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if not mob:
		return Status.FAILURE

	# Mantém suporte caso waypoints fixos tenham sido definidos manualmente
	if mob.patrol_points.size() >= 2:
		var idx: int = bb.get("patrol_index", 0)
		var fixed_status := mob.move_towards(mob.patrol_points[idx])
		if fixed_status == Status.SUCCESS:
			bb["patrol_index"] = (idx + 1) % mob.patrol_points.size()
		return Status.RUNNING

	# Sorteia um novo destino ao redor da posição atual quando não há alvo ativo
	if not bb.has("patrol_target"):
		var next_point := mob.pick_random_patrol_point()
		if next_point.distance_squared_to(mob.global_position) < 0.25:
			mob.stop_movement()
			return Status.RUNNING
		bb["patrol_target"] = next_point

	var status := mob.move_towards(bb["patrol_target"])
	if status == Status.SUCCESS or status == Status.FAILURE:
		bb.erase("patrol_target")

	return Status.RUNNING
