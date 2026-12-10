class_name KitPiece
extends Resource

@export var scene: PackedScene
@export_range(0.0, 100.0, 0.1, "or_greater") var weight := 1.0
@export var offset := Vector3.ZERO   ## correção de pivô desta peça
@export var min_spacing := 0.0   ## distância mínima (m) entre cópias desta peça
