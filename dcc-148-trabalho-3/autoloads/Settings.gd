extends Node
## Opções do jogador: volumes e iluminação. Salvas em user://settings.cfg.

const PATH := "user://settings.cfg"
const BUSES := ["Master", "Music", "SFX"]

var volumes := {"Master": 0.8, "Music": 0.8, "SFX": 0.8}   ## 0.0 a 1.0
var light_boost := 1.0     ## multiplicador da luz do jogador (0 a 4)
var brightness := 1.0      ## brilho geral (0.8 a 2.0)

var _base_light_energy := {}   ## energia original de cada luz, por instância


func _ready() -> void:
	_load()
	for b in BUSES:
		_apply_volume(b)
	get_tree().node_added.connect(_on_node_added)
	_apply_scene.call_deferred()


func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volume(bus)
	_save()


func set_light_boost(value: float) -> void:
	light_boost = value
	_apply_scene()
	_save()


func set_brightness(value: float) -> void:
	brightness = value
	_apply_scene()
	_save()


func _apply_volume(bus: String) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	var v: float = volumes[bus]
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


func _apply_scene() -> void:
	for l in get_tree().get_nodes_in_group("PlayerLight"):
		_apply_light(l)
	for w in get_tree().get_nodes_in_group("WorldEnv"):
		_apply_env(w)


func _on_node_added(n: Node) -> void:
	if n.is_in_group("PlayerLight") or n.is_in_group("WorldEnv"):
		_apply_scene.call_deferred()


func _apply_light(l: Node) -> void:
	if not l is Light3D:
		return
	var id := l.get_instance_id()
	if not _base_light_energy.has(id):
		_base_light_energy[id] = l.light_energy
	l.light_energy = _base_light_energy[id] * light_boost


func _apply_env(w: Node) -> void:
	if w is WorldEnvironment and w.environment:
		w.environment.adjustment_enabled = true
		w.environment.adjustment_brightness = brightness


func _save() -> void:
	var cfg := ConfigFile.new()
	for b in BUSES:
		cfg.set_value("audio", b, volumes[b])
	cfg.set_value("video", "light_boost", light_boost)
	cfg.set_value("video", "brightness", brightness)
	cfg.save(PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for b in BUSES:
		volumes[b] = cfg.get_value("audio", b, volumes[b])
	light_boost = cfg.get_value("video", "light_boost", 1.0)
	brightness = cfg.get_value("video", "brightness", 1.0)
