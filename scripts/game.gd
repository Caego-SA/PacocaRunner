extends Node3D
## Cena principal. Na Fase 0 só confirma que o projeto abre, exporta
## e que o material toon funciona. A Fase 1 troca o placeholder por
## Player, TrackManager e CameraRig de verdade.

@onready var _player: Node3D = $Player


func _ready() -> void:
	print("Paçoca Run iniciado. Recorde salvo: %d" % SaveManager.high_score)


func _process(delta: float) -> void:
	# Gira devagar o placeholder para mostrar as faixas de luz do cel shading.
	_player.rotate_y(delta * 1.5)
