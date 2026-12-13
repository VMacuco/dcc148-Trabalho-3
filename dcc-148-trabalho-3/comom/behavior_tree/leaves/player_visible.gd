class_name BTPlayerVisible
extends BTNode
## Retorna SUCCESS se o jogador estiver no cone de visão e com linha de visão livre.

func tick(actor: Node, _bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if mob and mob.is_player_visible():
		return Status.SUCCESS
	return Status.FAILURE
