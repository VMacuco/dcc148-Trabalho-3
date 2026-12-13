class_name BTHasRecentNoise
extends BTNode
## Retorna SUCCESS se houver um ruído registrado dentro do tempo limite.

func tick(actor: Node, bb: Dictionary) -> Status:
	var mob := actor as BaseMob
	if not mob or not bb.has("last_noise_position") or not bb.has("last_noise_time"):
		return Status.FAILURE

	var elapsed := Time.get_ticks_msec() - int(bb["last_noise_time"])
	if elapsed > mob.noise_timeout_ms:
		bb.erase("last_noise_position")
		bb.erase("last_noise_time")
		return Status.FAILURE

	return Status.SUCCESS
