extends OmniLight3D

@export_range(0.0, 0.5) var intensity := 0.12
@export var speed := 12.0

var _noise := FastNoiseLite.new()
var _base_energy := 0.0
var _time := 0.0

func _ready() -> void:
	_base_energy = light_energy
	_noise.seed = randi()   # cada chama tremula de um jeito
	_noise.frequency = 0.5

func _process(delta: float) -> void:
	_time += delta * speed
	light_energy = _base_energy * (1.0 + _noise.get_noise_1d(_time) * intensity)


func _on_exit_area_body_entered(body: Node3D) -> void:
	pass # Replace with function body.
