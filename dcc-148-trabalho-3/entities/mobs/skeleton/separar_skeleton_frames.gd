@tool
extends EditorScript

const SIMULAR := false
const PASTA := "res://entities/mobs/skeleton/animations"
const ANGULOS := ["000", "045", "090", "135", "180", "225", "270", "315"]

# Ações que continuam enquanto o estado estiver ativo.
const CONTINUAS := [
	"idle_simple", "walk_forward", "run_forward", "run_backpedal", "block_blocking",
]

# Ações que precisam terminar. Ações fora das listas ficam intactas.
const UMA_VEZ := [
	"attack_combo", "attack_powerful_injump", "attack_slash_01",
	"attack_slash_02", "attack_turn_injump", "attack_turn_onground",
	"block_hit", "block_transition", "cast_simple", "cast_powerful",
	"death_backward", "death_forward", "idle_lookup", "impact_body",
	"impact_head", "jump_fromidle", "jump_fromrun", "kick", "run_180_reverse",
]


func _run() -> void:
	var pasta_absoluta := ProjectSettings.globalize_path(PASTA)
	if not DirAccess.dir_exists_absolute(pasta_absoluta):
		push_error("ABORTADO: não achei " + PASTA)
		return

	var par := RegEx.new()
	var campo := RegEx.new()
	if par.compile("(?m)^[ \t]*\"loop\"[ \t]*:[ \t]*(true|false|[012])[ \t]*,[ \t]*\r?\n[ \t]*\"name\"[ \t]*:[ \t]*&?\"([^\"\r\n]+)\"") != OK:
		push_error("ABORTADO: padrão de leitura inválido.")
		return
	if campo.compile("(?m)^[ \t]*\"loop\"[ \t]*:") != OK:
		push_error("ABORTADO: padrão de conferência inválido.")
		return

	var planos: Array[Dictionary] = []
	var arquivos := DirAccess.get_files_at(pasta_absoluta)
	arquivos.sort()

	# Confere o lote inteiro antes de fazer qualquer alteração no disco.
	for arquivo in arquivos:
		if not arquivo.ends_with(".tres"):
			continue
		var acao := arquivo.get_basename().to_lower()
		var repetir := CONTINUAS.has(acao)
		if not repetir and not UMA_VEZ.has(acao):
			print("Mantido sem revisão automática: ", arquivo)
			continue

		var caminho := PASTA.path_join(arquivo)
		var entrada := FileAccess.open(caminho, FileAccess.READ)
		if entrada == null:
			push_error("ABORTADO: não consegui ler " + caminho)
			return
		var original := entrada.get_as_text()
		entrada.close()
		if not original.get_slice("\n", 0).contains("type=\"SpriteFrames\""):
			push_error("ABORTADO: não parece ser um SpriteFrames: " + caminho)
			return

		var pares := par.search_all(original)
		if pares.size() != ANGULOS.size() or campo.search_all(original).size() != pares.size():
			push_error("ABORTADO: esperava oito campos de loop reconhecíveis em " + caminho)
			return

		var vistos := {}
		var partes := PackedStringArray()
		var inicio := 0
		var alterados := 0
		for m in pares:
			var nome := m.get_string(2).to_lower()
			var angulo := nome.right(3)
			if nome != acao + "_" + angulo or not ANGULOS.has(angulo) or vistos.has(angulo):
				push_error("ABORTADO: animação inesperada ou duplicada em " + caminho + ": " + nome)
				return
			vistos[angulo] = true

			var atual := m.get_string(1)
			var booleano := atual == "true" or atual == "false"
			var novo := ""
			if booleano:
				novo = "true" if repetir else "false"
			else:
				novo = "1" if repetir else "0"

			if novo != atual:
				partes.append(original.substr(inicio, m.get_start(1) - inicio))
				partes.append(novo)
				inicio = m.get_end(1)
				alterados += 1

		if alterados == 0:
			print(arquivo, ": já estava correto.")
			continue

		partes.append(original.substr(inicio))
		print(arquivo, ": ", alterados, " de 8 ângulos para ajustar; loop ", "ligado" if repetir else "desligado")
		planos.append({"caminho": caminho, "novo": "".join(partes)})

	if SIMULAR or planos.is_empty():
		print("Conferência OK: ", planos.size(), " arquivos para ajustar. Nenhum original alterado.")
		return

	var lote := str(Time.get_ticks_usec())
	var temporarios: Array[String] = []
	var originais_movidos: Array[Dictionary] = []

	# Prepara e relê todas as cópias antes de tocar nos originais.
	for plano in planos:
		var caminho := ProjectSettings.globalize_path(str(plano["caminho"]))
		var temp := caminho + "." + lote + ".loop_tmp"
		var backup := caminho + "." + lote + ".loop.bak"
		if FileAccess.file_exists(temp) or FileAccess.file_exists(backup):
			_limpar(temporarios)
			push_error("ABORTADO: já existe um temporário ou backup com o mesmo nome.")
			return
		temporarios.append(temp)
		var saida := FileAccess.open(temp, FileAccess.WRITE)
		if saida == null:
			_limpar(temporarios)
			push_error("ABORTADO: não consegui preparar " + caminho)
			return
		var novo_texto := str(plano["novo"])
		saida.store_string(novo_texto)
		saida.close()
		if FileAccess.get_file_as_string(temp) != novo_texto:
			_limpar(temporarios)
			push_error("ABORTADO: cópia não conferiu para " + caminho)
			return
		plano["absoluto"] = caminho
		plano["temp"] = temp
		plano["backup"] = backup

	for plano in planos:
		var caminho := str(plano["absoluto"])
		var backup := str(plano["backup"])
		if DirAccess.rename_absolute(caminho, backup) != OK:
			_restaurar(originais_movidos)
			_limpar(temporarios)
			push_error("ABORTADO: não consegui criar backup de " + caminho)
			return
		originais_movidos.append(plano)
		if DirAccess.rename_absolute(str(plano["temp"]), caminho) != OK:
			_restaurar(originais_movidos)
			_limpar(temporarios)
			push_error("ABORTADO: não consegui publicar " + caminho)
			return

	print("Fim: ", planos.size(), " arquivos ajustados. Backups .loop.bak guardados.")
	EditorInterface.get_resource_filesystem().scan()


func _restaurar(movidos: Array[Dictionary]) -> void:
	for plano in movidos:
		var backup := str(plano["backup"])
		var caminho := str(plano["absoluto"])
		if DirAccess.rename_absolute(backup, caminho) != OK:
			push_error("Não consegui restaurar automaticamente. Preserve o backup: " + backup)


func _limpar(caminhos: Array[String]) -> void:
	for caminho in caminhos:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
