class_name BTActMoveToTarget
extends BTNode
## Move o mob até uma posição armazenada no Blackboard usando NavigationAgent3D.

var _bb_key: String

func _init(bb_key: String) -> void:
	_bb_key = bb_key

#func tick(actor: Node, bb: Dictionary) -> Status:
	#var mob := actor as BaseMob
	#if not mob or not bb.has(_bb_key):
		#return Status.FAILURE
#
	#var target_pos: Vector3 = bb[_bb_key]
	#var status := mob.move_towards(target_pos)
	#if status == Status.SUCCESS:
		#bb.erase(_bb_key)
	#return status

func tick(actor: Node, bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if not mob or not bb.has(_bb_key):
		return Status.FAILURE

	# Só a perseguição ao jogador espera. Patrulha e investigação ficam iguais.
	var wait_key := "skeleton_resume_chase_since_ms"
	if _bb_key == "last_known_player_pos" and bb.has(wait_key):
		if not mob.has_valid_player():
			bb.erase(wait_key)
		elif mob.get_distance_to_player() <= mob.attack_range + 0.3:
			bb[wait_key] = -1
			mob.stop_movement()
			return Status.RUNNING
		else:
			var now := Time.get_ticks_msec()
			var since := int(bb[wait_key])
			if since < 0:
				since = now
				bb[wait_key] = since
			if now - since < 250:
				mob.stop_movement()
				return Status.RUNNING
			bb.erase(wait_key)

	var target_pos: Vector3 = bb[_bb_key]
	var status := mob.move_towards(target_pos)
	if status == Status.SUCCESS:
		bb.erase(_bb_key)
	return status
