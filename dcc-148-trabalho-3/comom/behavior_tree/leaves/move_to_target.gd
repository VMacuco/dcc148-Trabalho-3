class_name BTActMoveToTarget
extends BTNode
## Move o mob até uma posição armazenada no Blackboard usando NavigationAgent3D.

var _bb_key: String

func _init(bb_key: String) -> void:
	_bb_key = bb_key

func tick(actor: Node, bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if not mob or not bb.has(_bb_key):
		return Status.FAILURE

	var target_pos: Vector3 = bb[_bb_key]
	var status := mob.move_towards(target_pos)
	if status == Status.SUCCESS:
		bb.erase(_bb_key)
	return status
