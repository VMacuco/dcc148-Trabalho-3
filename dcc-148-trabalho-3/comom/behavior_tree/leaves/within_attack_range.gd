class_name BTWithinAttackRange
extends BTNode
## Retorna SUCCESS se o jogador estiver dentro de attack_range.

func tick(actor: Node, _bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if not mob or not mob.has_valid_player():
		return Status.FAILURE

	if mob.get_distance_to_player() <= mob.attack_range:
		return Status.SUCCESS
	return Status.FAILURE
