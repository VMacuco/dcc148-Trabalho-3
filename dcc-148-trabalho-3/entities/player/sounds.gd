class_name PlayerAudio
extends Node3D

@onready var attack_audio: AudioStreamPlayer3D = $AttackAudio
@onready var fireball_audio: AudioStreamPlayer3D = $FireballAudio
@onready var shield_audio: AudioStreamPlayer3D = $AuraAudio
@onready var hurt_audio: AudioStreamPlayer3D = $HurtAudio
@onready var footstep_audio: AudioStreamPlayer3D = $FootstepAudio
@onready var todd_approved_audio: AudioStreamPlayer3D = $ToddAPPROVEDAudio


func _ready() -> void:
	PlayerManager.damaged.connect(_on_damaged)


func play_attack() -> void:
	_play_varied(attack_audio, 0.92, 1.08)


func play_fireball() -> void:
	_play_varied(fireball_audio, 0.95, 1.05)


func start_shield() -> void:
	if not shield_audio.playing:
		shield_audio.pitch_scale = randf_range(0.96, 1.04)
		shield_audio.play()


func stop_shield() -> void:
	if shield_audio.playing:
		shield_audio.stop()


func play_step() -> void:
	_play_varied(footstep_audio, 0.88, 1.12)


func _on_damaged(_amount: float) -> void:
	if not PlayerManager.is_blocking:
		_play_varied(hurt_audio, 0.95, 1.05)


func _play_varied(player: AudioStreamPlayer3D, min_pitch: float, max_pitch: float) -> void:
	player.pitch_scale = randf_range(min_pitch, max_pitch)
	player.play()

func play_shout() -> void:
	todd_approved_audio.pitch_scale = 1.0
	todd_approved_audio.play()
