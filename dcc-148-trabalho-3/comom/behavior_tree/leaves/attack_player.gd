class_name BTActAttackPlayer
extends BTNode
## Para o movimento e executa o ataque contra o jogador.

func tick(actor: Node, _bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if not mob:
		return Status.FAILURE

	mob.stop_movement()
	mob.face_player()
	mob.perform_attack()
	return Status.SUCCESS
