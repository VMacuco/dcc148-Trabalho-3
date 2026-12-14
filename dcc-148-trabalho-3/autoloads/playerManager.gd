extends Node
## Estado do jogador (autoload). Não sabe nada de input nem de cena.
## O player.gd cuida de movimento/ataque/cooldowns e consulta/altera este estado.

signal hp_changed(hp: float, max_hp: float)
signal mp_changed(mp: float, max_mp: float)
signal damaged(amount: float)
signal died
signal MP_insuficient

const MAX_HP := 60.0
const MAX_MP := 30.0
const MP_REGEN := 0.3          ## PM por segundo
const MP_REGEN_DELAY := 2.0    ## depois de gastar PM, espera isso antes de regenerar

var HP := MAX_HP
var MP := MAX_MP
var is_blocking := false
var block_reduction := 0.5     ## usado pelo DamageApplier (bloqueio = -50%)
var is_dead := false

var _regen_cd := 0.0

const DEFAULT_NAME := "Pária"
const GOD_MODE_CODE := "IDDQ"
const TODD_HOWARD_APPROVED_CODE := "DOVAHKIIN"

var is_god_mode: bool:
	get:
		return player_name.to_upper() == GOD_MODE_CODE

var is_todd_howard_approved: bool:
	get:
		return player_name.to_upper() == TODD_HOWARD_APPROVED_CODE

var player_name := DEFAULT_NAME:
	set(v):
		player_name = v.strip_edges() if v.strip_edges() != "" else DEFAULT_NAME
		if is_god_mode:
			HP = MAX_HP
			MP = MAX_MP
			hp_changed.emit(HP, MAX_HP)
			mp_changed.emit(MP, MAX_MP)
		if is_todd_howard_approved:
			HP = MAX_HP
			MP = MAX_MP
			hp_changed.emit(HP, MAX_HP)
			mp_changed.emit(MP, MAX_MP)

func _ready() -> void:
	reset()


func _process(delta: float) -> void:
	
	if is_dead:
		return
	if _regen_cd > 0.0:
		_regen_cd -= delta
	elif MP < MAX_MP and not is_blocking:   # escudo ativo não regenera
		MP = minf(MAX_MP, MP + MP_REGEN * delta)
		mp_changed.emit(MP, MAX_MP)


## Gasta PM. Retorna false (sem gastar) se não houver PM suficiente.
## Chamada pelo DamageApplier (bloqueio) e pelo player (magias).
func spend_mp(value: float) -> bool:
	if is_god_mode:
		return true
	if MP < value:
		MP_insuficient.emit()
		return false
	MP -= value
	_regen_cd = MP_REGEN_DELAY
	mp_changed.emit(MP, MAX_MP)
	return true


func take_damage(amount: float) -> void:
	if is_dead:
		return
	HP = maxf(0.0, HP - amount)
	hp_changed.emit(HP, MAX_HP)
	damaged.emit(amount)
	if HP <= 0.0:
		is_dead = true
		is_blocking = false
		died.emit()


## Chamar ao reiniciar a run.
func reset() -> void:
	HP = MAX_HP
	MP = MAX_MP
	is_blocking = false
	is_dead = false
	_regen_cd = 0.0
	hp_changed.emit(HP, MAX_HP)
	mp_changed.emit(MP, MAX_MP)
