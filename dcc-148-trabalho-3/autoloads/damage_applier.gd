extends Node
## Aplicação genérica de dano (estilo Tormenta20: N dados de X lados).

signal damage_applied(target: Node, amount: int, rolls: PackedInt32Array)

## Retorna o dano final causado.
func apply(target: Node, instances: int, max_per_instance: int,
		blockable := true, source: Node = null) -> int:
	if target == null or not target.has_method("take_damage"):
		return 0

	var rolls := PackedInt32Array()
	var total := 0
	for i in instances:
		var r := randi_range(1, max_per_instance)
		rolls.append(r)
		total += r

	if blockable and target.is_in_group("Player") and PlayerManager.is_blocking:
		total = maxi(1, roundi(total * (1.0 - PlayerManager.block_reduction)))

	target.take_damage(total, source)
	damage_applied.emit(target, total, rolls)
	return total
