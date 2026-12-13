extends Area3D

var _used = false

func _on_body_entered(body: Node3D) -> void:
	if _used or not body.is_in_group("Player"):
		return
	if PlayerManager.is_dead:
		return
	_used = true                     # evita chamar victory() duas vezes
	GameManager.victory.call_deferred()
