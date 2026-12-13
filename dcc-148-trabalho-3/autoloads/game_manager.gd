extends Node
## Orquestra a run: espera a dungeon ficar pronta, posiciona o player no PlayerSpawn
## e reinicia com uma dungeon nova. Autoload: res://autoloads/game_manager.gd

signal run_started
signal run_restarted

const PLAYER_SCENE := preload("res://entities/player/player.tscn")

var player: CharacterBody3D
var generator: DungeonGenerator

var used_seed: int:
	get:
		return generator.used_seed if generator else 0


func _ready() -> void:
	print("GM [1] autoload carregado")
	# Autoloads iniciam antes da cena atual; espera a cena terminar o _ready dela.
	await get_tree().process_frame
	print("GM [2] cena atual: ", get_tree().current_scene)

	generator = _find_generator()
	print("GM [3] generator = ", generator)
	if generator == null:
		print("GM [3] sem gerador no grupo 'dungeon_generator' -> não vou segurar o player")
		return   # cena de teste sem dungeon: o player já está colocado à mão

	player = get_tree().get_first_node_in_group("Player") as CharacterBody3D
	print("GM [4] player já na cena = ", player)
	if player == null:
		player = PLAYER_SCENE.instantiate() as CharacterBody3D
		_hold_player()
		get_tree().current_scene.add_child(player)
		print("GM [4] player instanciado pelo GameManager")
	else:
		_hold_player()
		print("GM [4] player existente foi segurado")

	generator.dungeon_generated.connect(_on_dungeon_generated)
	print("GM [5] aguardando dungeon_generated...")


## Procura o DungeonGenerator: grupo, raiz da cena ou qualquer nó filho.
func _find_generator() -> DungeonGenerator:
	var grouped := get_tree().get_first_node_in_group("dungeon_generator")
	if grouped is DungeonGenerator:
		return grouped
	var root := get_tree().current_scene
	if root is DungeonGenerator:
		return root
	if root != null:
		for n in root.find_children("*", "Node3D", true, false):
			if n is DungeonGenerator:
				return n
	return null


## Gera uma dungeon nova (seed nova) e recomeça a run.
func restart() -> void:
	PlayerManager.reset()
	if generator == null:
		get_tree().reload_current_scene()
		return
	_hold_player()
	generator.generate(-1)
	run_restarted.emit()


func _on_dungeon_generated() -> void:
	print("GM [6] dungeon_generated recebido")
	var spawn := generator.get_player_spawn()
	if spawn == null:
		push_error("GameManager: a sala de spawn não tem um Marker3D chamado 'PlayerSpawn'.")
		return
	print("GM [7] PlayerSpawn em ", spawn.global_position)
	# A origem do Player fica nos pés, então basta usar a posição do marcador.
	player.global_position = spawn.global_position
	player.global_rotation.y = spawn.global_rotation.y
	player.velocity = Vector3.ZERO
	_release_player()
	print("GM [8] Run iniciada. Seed: %d | player em %s" % [used_seed, player.global_position])
	run_started.emit()


## Player parado e invisível enquanto a dungeon é gerada.
func _hold_player() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false


func _release_player() -> void:
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
