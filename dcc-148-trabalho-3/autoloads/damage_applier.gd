extends Node
## Aplicação genérica de dano (estilo Tormenta20: N dados de X lados).

signal damage_applied(target: Node, amount: int, rolls: PackedInt32Array)
const BLOCK_MP_COST = 3.0

func apply(target: Node, instances: int, max_per_instance: int,
		blockable := true, source: Node = null, bonus := 0) -> int:
	if target == null or not target.has_method("take_damage"):
		return 0

	var rolls := PackedInt32Array()
	var total := bonus
	for i in instances:
		var r := randi_range(1, max_per_instance)
		rolls.append(r)
		total += r

	if blockable and target.is_in_group("Player") and PlayerManager.is_blocking:
		if PlayerManager.spend_mp(BLOCK_MP_COST):   # sem PM, o bloqueio falha
			total = maxi(1, roundi(total * (1.0 - PlayerManager.block_reduction)))

	target.take_damage(total, source)
	damage_applied.emit(target, total, rolls)
	return total


## Dano em esfera. Cada alvo rola o próprio dano. Usada pela bola de fogo e pelo barril.
func apply_area(world: World3D, origin: Vector3, radius: float, instances: int,
		max_per_instance: int, mask: int, source: Node = null,
		exclude: Array[RID] = [], bonus := 0) -> void:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), origin)
	q.collision_mask = mask
	q.collide_with_areas = true       # hurtboxes são Area3D
	q.exclude = exclude
	var seen := {}
	for hit in world.direct_space_state.intersect_shape(q, 32):
		var col := hit.collider as Node
		var target: Node = col.get("body") if col is Area3D else col
		if target == null or seen.has(target):
			continue
		seen[target] = true
		apply(target, instances, max_per_instance, true, source, bonus)
