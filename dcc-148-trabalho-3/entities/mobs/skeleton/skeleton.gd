class_name Skeleton
extends BaseMob

## Mob padrão: Esqueleto com 10 PV, ataque 1d8+5 e cooldown de 1,5s.

func _ready() -> void:
	add_to_group(&"Skeleton")
	max_health = 15
	move_speed = 2.8
	attack_instances = 1
	attack_sides = 8
	attack_bonus = 5
	attack_range = 1.8
	attack_cooldown = 1.5
	vision_range = 20.0
	vision_angle_deg = 85.0
	behavior_enabled = false # O esqueleto nasce com a IA pausada, mas a física continua.
	attack_hitbox_controlled_by_animation = true # O Slash define quando a hitbox causa dano.
	super._ready()
	attacked.connect(_on_attacked_visual) # Escolhe o Slash quando a IA dispara um golpe.
	body_sprite.animation_finished.connect(_on_attack_animation_finished) # Volta ao idle/walk quando o Slash termina.
	body_sprite.frame_changed.connect(_on_attack_frame_changed) # Abre a hitbox na segunda metade do Slash.
	#ResourceLoader.load_threaded_request(ANIMATIONS_DIR + "walk_forward.tres")
	var idle_frames := body_sprite.sprite_frames # Aproveita o idle que já está na cena.
	if idle_frames != null and idle_frames.has_animation(&"idle_simple_000"):
		_shared_frames["idle_simple"] = idle_frames # Compartilha esse recurso sem pedir outra carga.
	_request_action("walk_forward") # Começa pela caminhada; os Slashes entram depois.
@onready var body_sprite: AnimatedSprite3D = $AnimatedSprite3D
		
const ANIMATIONS_DIR := "res://entities/mobs/skeleton/animations/"
const MIN_WALK_SPEED_SQUARED := 0.01
# Ações que a fila prepara em segundo plano, na ordem da lista.
const WARM_ACTIONS := [
	"idle_simple",
	"walk_forward",
	"attack_slash_01",
	"attack_slash_02",
	"death_backward",
]

static var _shared_frames: Dictionary = {} # Guarda os .tres prontos para todos os esqueletos.
static var _requested_actions: Dictionary = {} # Guarda pedidos em andamento pra não pedir duas vezes.

var _attack_action := ""
var _restart_attack := false
var _last_attack_action := ""
var _attack_hitbox_started := false

# Marca quando o ataque começou a esperar por um .tres ainda não disponível.
var _attack_wait_started_ms := -1


# Escolhe a ação e o ângulo, sem usar load() na troca.
func _process(_delta: float) -> void:
	# Confere o pedido ativo mesmo se o esqueleto já mudou de ação.
	for pending in _requested_actions.keys():
		if int(_requested_actions[pending]) == 0:
			_get_ready_frames(str(pending))

	# Depois de morrer, não volta pro idle nem pra caminhada.
	if not is_alive:
		_process_death() # Toca a morte quando o arquivo estiver pronto.
		return # Pula as outras animações.

	_update_warmup() # Confere as cinco animações e libera a IA quando estiverem prontas.

	# Idle parado, caminhada em movimento, Slash com prioridade.
	var real_velocity := get_real_velocity()
	var horizontal_speed_squared := Vector2(real_velocity.x, real_velocity.z).length_squared()
	var attacking := not _attack_action.is_empty()
	var action := "idle_simple"
	if attacking:
		action = _attack_action
	elif is_on_floor() and horizontal_speed_squared > MIN_WALK_SPEED_SQUARED:
		action = "walk_forward"

	_request_action(action) # A ação que o esqueleto precisa agora tem prioridade.
	var frames := _get_ready_frames(action) # Só entrega o recurso se estiver pronto.
	
	if frames == null:
		if attacking:
			var now := Time.get_ticks_msec() # Mede só a espera pelo arquivo, não o golpe inteiro.
			if _attack_wait_started_ms < 0:
				_attack_wait_started_ms = now # Marca o primeiro quadro em que o recurso faltou.
			var failed := int(_requested_actions.get(action, -1)) > 0 # O loader já avisou de uma falha.
			if failed or now - _attack_wait_started_ms >= 350:
				hitbox.end_attack() # Um Slash indisponível nunca deixa a hitbox ativa.
				_attack_hitbox_started = false
				_attack_action = "" # Pula apenas o visual indisponível.
				_restart_attack = false # Descarta o reinício visual pendente.
				attack_animation_active = false # Não deixa a IA presa esperando o arquivo.
				_attack_wait_started_ms = -1 # Limpa o contador antes do próximo ataque.
		return # Mantém o visual atual sem bloquear o jogo.
	_attack_wait_started_ms = -1 # O recurso está pronto; o fim do Slash libera o movimento.

	# Continua escolhendo os oito ângulos. Sem câmera válida, usa a frente.
	var sector := 0
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var camera_local := to_local(camera.global_position)
		if Vector2(camera_local.x, camera_local.z).length_squared() >= 0.0001:
			var angle := rad_to_deg(atan2(camera_local.x, -camera_local.z))
			sector = posmod(roundi(angle / 45.0), 8)
	var anim := StringName("%s_%03d" % [action, sector * 45])

	# Evita iniciar um Slash que não tem quadros ou não existe naquele ângulo.
	if not frames.has_animation(anim) or frames.get_frame_count(anim) == 0:
		if attacking:
			push_warning("Slash sem animação: " + String(anim))
			hitbox.end_attack() # Fecha a janela de dano se faltar o ângulo.
			_attack_hitbox_started = false
			_attack_action = ""
			_restart_attack = false
			attack_animation_active = false
		return

	var same_action := body_sprite.sprite_frames == frames
	var restart := attacking and _restart_attack
	if same_action and body_sprite.animation == anim and body_sprite.is_playing() and not restart:
		return # Não reinicia uma animação que já está tocando.

	# Preserva o avanço se mudou só o ângulo.
	var keep_frame := same_action and body_sprite.is_playing() and not restart
	var old_frame := body_sprite.frame
	var old_progress := body_sprite.frame_progress
	if not same_action:
		body_sprite.sprite_frames = frames

	var playback_speed := 1.0
	if attacking:
		var fps := frames.get_animation_speed(anim)
		if fps > 0.0:
			playback_speed = maxf(1.0, 14.0 / fps) # Preserva o ajuste visual dos Slashes.
	if restart:
		body_sprite.stop()
		_restart_attack = false
	body_sprite.play(anim, playback_speed)
	if keep_frame and old_frame < frames.get_frame_count(anim):
		body_sprite.set_frame_and_progress(old_frame, old_progress)
		
		
# Escolhe a animação visual quando a IA confirma um novo golpe.
func _on_attacked_visual() -> void:
	hitbox.end_attack() # Cada golpe começa sem dano até chegar à metade dos quadros.
	_attack_hitbox_started = false
	if _last_attack_action.is_empty(): # Ainda não houve nenhum golpe.
		_attack_action = "attack_slash_01" if randi_range(0, 1) == 0 else "attack_slash_02" # Sorteia só o primeiro.
	elif _last_attack_action == "attack_slash_01": # Se o anterior foi o Slash 1...
		_attack_action = "attack_slash_02" # ...o próximo é o Slash 2.
	else:
		_attack_action = "attack_slash_01" # Depois do Slash 2, volta pro Slash 1.
	
	_last_attack_action = _attack_action # Guarda a escolha pra alternar no próximo golpe.
	
	# Impede a perseguição enquanto a animação do golpe estiver ativa.
	attack_animation_active = true
	_restart_attack = true # Manda o visual começar o novo golpe no quadro zero.


# Ativa o dano uma única vez, a partir do décimo quadro em um Slash de 20 quadros.
func _on_attack_frame_changed() -> void:
	if not is_alive or _attack_action.is_empty() or _restart_attack or _attack_hitbox_started:
		return
	if not String(body_sprite.animation).begins_with(_attack_action + "_"):
		return
	var frames := body_sprite.sprite_frames
	if frames == null:
		return
	var frame_count := frames.get_frame_count(body_sprite.animation)
	if frame_count == 0:
		return
	var first_damage_frame := ceili(frame_count / 2.0) - 1
	if body_sprite.frame >= first_damage_frame:
		hitbox.start_attack() # A HitBox registra cada alvo e impede segundo dano no mesmo Slash.
		_attack_hitbox_started = true


# Libera idle ou caminhada quando a animação do golpe termina.
func _on_attack_animation_finished() -> void:
	if _attack_action.is_empty() or _restart_attack: # Ignora fins de animação fora do golpe ativo.
		return
	if String(body_sprite.animation).begins_with(_attack_action + "_"): # Aceita qualquer ângulo do Slash atual.
		hitbox.end_attack() # A janela de dano termina junto com o Slash.
		_attack_hitbox_started = false
		_attack_action = "" # Limpa o golpe e devolve a escolha ao idle/walk.
		# Devolve o controle à IA quando o Slash termina.
		attack_animation_active = false
		
		
# Pede um .tres em segundo plano, sem duplicar pedidos entre os esqueletos.
func _request_action(action: String) -> void:
	if _shared_frames.has(action): # Já está pronto; reutiliza o recurso.
		return

	var now := Time.get_ticks_msec() # Marca o horário pra espaçar novas tentativas.
	var retry_at := int(_requested_actions.get(action, -1)) # 0 = carregando; positivo = quando tentar de novo.
	if retry_at == 0 or now < retry_at: # Já tem pedido, ou ainda não chegou a hora de repetir.
		return
	if _requested_actions.values().has(0): # Deixa carregar só um arquivo por vez.
		return

	var path := ANIMATIONS_DIR + action + ".tres" # Monta o caminho do recurso dessa ação.
	var error := ResourceLoader.load_threaded_request(path, "SpriteFrames") # Inicia a carga sem esperar.
	if error == OK:
		_requested_actions[action] = 0 # Marca o pedido como ativo para todos os esqueletos.
	else:
		_requested_actions[action] = now + 1000 # Se falhar, permite outra tentativa após um segundo.
		push_warning("Falha ao pedir %s: %s" % [path, error_string(error)]) # Mostra a falha na aba Saída.

# Consulta a carga sem esperar no quadro; retorna null se ela ainda não estiver pronta.
func _get_ready_frames(action: String) -> SpriteFrames:
	if _shared_frames.has(action): # Outro esqueleto pode já ter guardado o recurso.
		return _shared_frames[action] as SpriteFrames
	if int(_requested_actions.get(action, -1)) != 0:
		return null # Não existe pedido ativo pra essa ação.

	var path := ANIMATIONS_DIR + action + ".tres" # Usa o mesmo caminho enviado no pedido.
	var status := ResourceLoader.load_threaded_get_status(path) # Consulta sem bloquear.
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null # Continua o jogo e consulta novamente no próximo quadro.

	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var frames := ResourceLoader.load_threaded_get(path) as SpriteFrames # Já terminou, então pode pegar.
		_requested_actions.erase(action) # Libera a vez do próximo arquivo.
		if frames != null:
			_shared_frames[action] = frames # Todos os esqueletos passam a usar o mesmo recurso.
			return frames
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		ResourceLoader.load_threaded_get(path) # Encerra o pedido que já falhou, sem esperar por uma carga ativa.

	_requested_actions[action] = Time.get_ticks_msec() + 1000 # Permite nova tentativa após um segundo.
	push_warning("Não consegui carregar " + path) # Mostra qual recurso falhou na aba Saída.
	return null
	
# Marca o início da espera pelo recurso de morte.
var _death_wait_started_ms := -1

# O esqueleto pede a animação antes de remover o próprio nó.
func _on_death_started() -> void:
	hitbox.end_attack() # A morte interrompe qualquer janela de dano restante.
	_attack_hitbox_started = false
	_attack_action = "" # A morte interrompe o visual do ataque.
	_restart_attack = false # Descarta o reinício de golpe que estiver pendente.
	attack_animation_active = false # Encerra o estado visual do golpe.
	body_sprite.pause() # Mantém o último quadro até a morte estar pronta.
	_death_wait_started_ms = Time.get_ticks_msec() # Permite limitar a espera se a carga falhar.
	_request_action("death_backward") # Pede só esta morte, sem travar o jogo.


# Toca só a morte, sem deixar idle ou caminhada tomarem o lugar dela.
func _process_death() -> void:
	if _death_wait_started_ms < 0:
		return # A animação já começou: agora o sinal de fim vai remover o nó.

	const DEATH_ACTION := "death_backward"
	_request_action(DEATH_ACTION) # Se a fila estava ocupada, tenta pedir de novo.
	var frames := _get_ready_frames(DEATH_ACTION) # Consulta a carga sem esperar no quadro.
	if frames == null:
		var failed := int(_requested_actions.get(DEATH_ACTION, -1)) > 0
		if failed or Time.get_ticks_msec() - _death_wait_started_ms >= 1500:
			queue_free() # Se o recurso falhou, não deixa o esqueleto morto preso na sala.
		return

	var sector := 0 # Usa a frente se não houver uma câmera válida.
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var camera_local := to_local(camera.global_position)
		if Vector2(camera_local.x, camera_local.z).length_squared() >= 0.0001:
			var angle := rad_to_deg(atan2(camera_local.x, -camera_local.z))
			sector = posmod(roundi(angle / 45.0), 8) # Escolhe o ângulo da morte ao começar.
	var anim := StringName("%s_%03d" % [DEATH_ACTION, sector * 45])
	if not frames.has_animation(anim) or frames.get_frame_count(anim) == 0:
		push_warning("Morte sem quadros: " + String(anim))
		queue_free() # Também remove o nó se o ângulo estiver faltando.
		return

	_death_wait_started_ms = -1 # Marca que o visual da morte começou.
	body_sprite.sprite_frames = frames # Usa o recurso de morte já pronto.
	body_sprite.animation_finished.connect(queue_free, CONNECT_ONE_SHOT) # Remove só quando terminar.
	body_sprite.play(anim) # Toca o ângulo escolhido uma vez, com o loop desligado no .tres.

# Só permite que o esqueleto comece a andar com o walk pronto.
func move_towards(target_pos: Vector3) -> BTNode.Status:
	if not _shared_frames.has("walk_forward"):
		_request_action("walk_forward") # Pede a caminhada pela fila, sem duplicar a carga.
		stop_movement() # Zera o deslocamento horizontal enquanto espera.
		return BTNode.Status.RUNNING # A IA continua tentando, sem desistir da rota.
	return super.move_towards(target_pos) # Reusa a navegação normal assim que o walk está pronto.
	

# Guarda a hora em que o preparo começou.
var _warmup_started_ms := -1


# Só libera a IA depois que as ações da lista estiverem prontas.
func _update_warmup() -> void:
	if behavior_enabled:
		return # O preparo já acabou para este esqueleto.

	var now := Time.get_ticks_msec() # Usa o relógio real pra limitar a espera.
	if _warmup_started_ms < 0:
		_warmup_started_ms = now # Marca o começo na primeira atualização.

	for action in WARM_ACTIONS:
		if _get_ready_frames(action) != null:
			continue # Já carregou; passa pra próxima ação da lista.
		if int(_requested_actions.get(action, -1)) > 0:
			push_error("Falha ao preparar a animação: " + action) # Mostra o nome na Saída.
			behavior_enabled = true # Sai do preparo sem deixar o jogo esperando para sempre.
			return
		if now - _warmup_started_ms >= 30000:
			push_error("Tempo esgotado ao preparar: " + action) # Mostra qual ação ficou pendente.
			behavior_enabled = true # Mantém a proteção se a carga não terminar.
			return
		_request_action(action) # Pede só a próxima ação que falta.
		return # A fila continua no próximo quadro, sem bloquear.

	behavior_enabled = true # As cinco ações estão prontas para o primeiro combate.
