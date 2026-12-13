@tool
extends EditorScript

# Primeiro rode com true: só mostra a comparação, sem gravar nada.
# Depois de conferir a Saída, troque para false e rode de novo.
const SIMULAR := false
# Deixe somente uma linha ACAO sem #.
#const ACAO := "attack_slash_02"
#const ACAO := "attack_combo"
#const ACAO := "attack_powerful_injump"
#const ACAO := "attack_slash_01"
#const ACAO := "attack_turn_injump"
#const ACAO := "attack_turn_onground"
#const ACAO := "block_blocking"
#const ACAO := "block_hit"
#const ACAO := "block_transition"
#const ACAO := "cast_powerful"
#const ACAO := "cast_powerup"
#const ACAO := "cast_simple"
#const ACAO := "death_backward"
#const ACAO := "death_forward"
#const ACAO := "idle_lookup"
#const ACAO := "idle_simple"
#const ACAO := "impact_body"
#const ACAO := "impact_head"
#const ACAO := "jump_fromidle"
#const ACAO := "jump_fromrun"
#const ACAO := "kick"
#const ACAO := "run_180_reverse"
#const ACAO := "run_backpedal"
#const ACAO := "run_forward"
const ACAO := "walk_forward"
const ASSETS := "res://assets/enemies/skeleton"
const DESTINO := "res://entities/mobs/skeleton/animations"
const ANGULOS := ["000", "045", "090", "135", "180", "225", "270", "315"]

func _run() -> void:
	var fonte := _achar_fonte(ASSETS)
	if fonte.is_empty() or not DirAccess.dir_exists_absolute(DESTINO):
		push_error("ABORTADO: não achei Source_1024x1024 ou a pasta de saída. Nenhum original foi alterado.")
		return

	var pastas: Dictionary = {}
	for pasta in DirAccess.get_directories_at(fonte):
		pastas[pasta.to_lower()] = fonte.path_join(pasta)

	var plano: Array[Dictionary] = []
	var total := 0
	var encontrou := false
	var lote := str(int(Time.get_unix_time_from_system())) + "_" + str(Time.get_ticks_usec())
	for arquivo in DirAccess.get_files_at(DESTINO):
		if arquivo.begins_with(".") or arquivo.get_extension().to_lower() != "tres":
			continue
		var acao := arquivo.get_basename().to_lower()
		if acao != ACAO.to_lower():
			continue
		encontrou = true
		if not pastas.has(acao):
			push_error("ABORTADO: " + arquivo + " não tem pasta correspondente. Nenhum original foi alterado.")
			return
		var caminho := DESTINO.path_join(arquivo)
		var frames := ResourceLoader.load(caminho, "SpriteFrames", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames
		if frames == null:
			push_error("ABORTADO: não consegui abrir " + caminho + ". Nenhum original foi alterado.")
			return

		var novos := _preencher_acao(frames, acao, str(pastas[acao]), false)
		if novos < 0:
			push_error("ABORTADO na conferência. Nenhum original foi alterado.")
			return
		if novos > 0:
			plano.append({
				"caminho": caminho,
				"acao": acao,
				"fonte": str(pastas[acao]),
				"novos": novos,
				"hash": FileAccess.get_sha256(caminho),
				"temporario": DESTINO.path_join(".tmp_" + lote + "_" + arquivo),
				"backup": caminho + "." + lote + ".bak",
			})
			total += novos

	if not encontrou:
		push_error("ABORTADO: não achei " + ACAO + ".tres em " + DESTINO)
		return

	print("Conferência OK: ", total, " quadros faltantes em ", plano.size(), " arquivos.")
	if SIMULAR or plano.is_empty():
		print("Nenhum original foi alterado.")
		return

	# Primeiro monta e salva cópias temporárias. Não toca nos originais.
	for item in plano:
		var frames := ResourceLoader.load(item["caminho"], "SpriteFrames", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames
		if frames == null or _preencher_acao(frames, item["acao"], item["fonte"], true) != item["novos"]:
			_limpar_temporarios(plano)
			push_error("ABORTADO ao montar as cópias. Nenhum original foi alterado.")
			return
		if ResourceSaver.save(frames, item["temporario"]) != OK:
			_limpar_temporarios(plano)
			push_error("ABORTADO ao salvar uma cópia. Nenhum original foi alterado.")
			return

	# Confere que ninguém salvou um original enquanto o lote era preparado.
	for item in plano:
		if FileAccess.get_sha256(item["caminho"]) != item["hash"] or FileAccess.file_exists(item["backup"]):
			_limpar_temporarios(plano)
			push_error("ABORTADO: arquivo alterado ou backup já existente. Nenhum original foi alterado.")
			return

	# Só troca os arquivos depois que o lote inteiro está pronto.
	var movidos: Array[Dictionary] = []
	for item in plano:
		if DirAccess.rename_absolute(item["caminho"], item["backup"]) != OK:
			_desfazer(movidos)
			_limpar_temporarios(plano)
			push_error("ABORTADO: não consegui guardar o original " + str(item["caminho"]))
			return
		movidos.append(item)
		if DirAccess.rename_absolute(item["temporario"], item["caminho"]) != OK:
			_desfazer(movidos)
			_limpar_temporarios(plano)
			push_error("ABORTADO: não consegui instalar " + str(item["caminho"]))
			return

	print("Fim: ", total, " quadros acrescentados. Os originais ficaram como .bak ao lado dos .tres.")

func _desfazer(movidos: Array[Dictionary]) -> void:
	for i in range(movidos.size() - 1, -1, -1):
		var item := movidos[i]
		var caminho: String = item["caminho"]
		var backup: String = item["backup"]
		# Se houver uma versão nova instalada, tira do caminho antes de restaurar.
		if FileAccess.file_exists(caminho) and DirAccess.rename_absolute(caminho, item["temporario"]) != OK:
			push_error("RESTAURE MANUALMENTE o original em: " + backup)
			continue
		if DirAccess.rename_absolute(backup, caminho) != OK:
			push_error("RESTAURE MANUALMENTE o original em: " + backup)

func _limpar_temporarios(plano: Array[Dictionary]) -> void:
	for item in plano:
		if FileAccess.file_exists(item["temporario"]):
			DirAccess.remove_absolute(item["temporario"])

func _preencher_acao(frames: SpriteFrames, acao: String, pasta: String, aplicar: bool) -> int:
	var total := 0
	for angulo in ANGULOS:
		var nome := StringName(acao + "_" + angulo)
		# Mantém o nome antigo do idle frontal, caso seja o único cadastrado.
		if acao == "idle_simple" and angulo == "000" and frames.has_animation(&"front_idle_simple"):
			if frames.has_animation(nome):
				push_error(acao + "/000: dois nomes de frente; não sei qual preencher.")
				return -1
			nome = &"front_idle_simple"

		var pngs := Array(_listar_pngs(pasta.path_join(angulo)))
		pngs.sort_custom(func(a: String, b: String) -> bool:
			return a.naturalnocasecmp_to(b) < 0
		)
		var tem_anim := frames.has_animation(nome)
		var atual := frames.get_frame_count(nome) if tem_anim else 0
		var esperado := pngs.size()
		var rotulo := str(nome) + " | " + str(atual) + "/" + str(esperado)
		if esperado == 0:
			push_error(rotulo + " sem PNGs na pasta.")
			return -1
		if atual > esperado:
			push_error(rotulo + " há mais quadros cadastrados do que PNGs.")
			return -1
		if atual == esperado:
			print(rotulo, " mantido; não adiciona nem substitui quadros")
			continue

		# Em animação parcial, só completa se os quadros atuais forem um
		# subconjunto em ordem dos PNGs esperados, com os mesmos caminhos.
		var presentes: Dictionary = {}
		var ultimo := -1
		var compativel := true
		for i in range(atual):
			var textura := frames.get_frame_texture(nome, i)
			var pos := pngs.find(textura.resource_path) if textura != null else -1
			if pos <= ultimo:
				compativel = false
				break
			presentes[pos] = true
			ultimo = pos
		if not compativel:
			push_error(rotulo + " conflito de caminho ou ordem.")
			return -1

		if aplicar:
			# Confere todos os PNGs faltantes antes de alterar esta animação.
			var texturas: Dictionary = {}
			for i in range(esperado):
				if presentes.has(i):
					continue
				var nova := ResourceLoader.load(str(pngs[i]), "Texture2D") as Texture2D
				if nova == null:
					push_error(rotulo + " falha ao abrir " + str(pngs[i]))
					return -1
				texturas[i] = nova

			if not tem_anim:
				frames.add_animation(nome)
				frames.set_animation_speed(nome, 12.0)
				frames.set_animation_loop(nome, acao.begins_with("idle_") or acao.begins_with("walk_") or acao.begins_with("run_"))
			# Inserir nos índices finais preserva os quadros e durações existentes.
			for i in range(esperado):
				if texturas.has(i):
					frames.add_frame(nome, texturas[i] as Texture2D, 1.0, i)
		var faltam := esperado - atual
		total += faltam
		print(rotulo, " +", faltam, " quadros")
	return total

func _achar_fonte(pasta: String) -> String:
	if not DirAccess.dir_exists_absolute(pasta):
		return ""
	if pasta.get_file().to_lower() == "source_1024x1024":
		return pasta
	for subpasta in DirAccess.get_directories_at(pasta):
		var achado := _achar_fonte(pasta.path_join(subpasta))
		if not achado.is_empty():
			return achado
	return ""

func _listar_pngs(pasta: String) -> PackedStringArray:
	var arquivos := PackedStringArray()
	if not DirAccess.dir_exists_absolute(pasta):
		return arquivos
	for arquivo in DirAccess.get_files_at(pasta):
		if arquivo.get_extension().to_lower() == "png" and not arquivo.to_lower().contains("shadow"):
			arquivos.append(pasta.path_join(arquivo))
	for subpasta in DirAccess.get_directories_at(pasta):
		if not subpasta.to_lower().contains("shadow"):
			arquivos.append_array(_listar_pngs(pasta.path_join(subpasta)))
	return arquivos
