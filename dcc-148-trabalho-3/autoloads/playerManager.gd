extends Node

var is_blocking := false
var HP: float
var MP: float
var regen_cd: float
var MAX_HP := 60
var MAX_MP := 30
var MP_REGEN := 0.3 # tem que ajustar, a ideia é ser 0.3/s
var MP_REGEN_DALAY := 2.0 #depois de gastar MP, demora 2s pra regenerar de novo 

func _ready()->void:
	HP = MAX_HP
	MP = MAX_MP
	regen_cd = 0.0


func spend_MP(value: float)->void:
	pass
