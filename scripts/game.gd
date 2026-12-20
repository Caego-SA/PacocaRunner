extends Node3D
## Cena principal: liga a Paçoca à pista, começa a corrida, continua depois de
## perder uma vida e recomeça depois do fim.
## A pista, a câmera, a carrocinha e o HUD reagem sozinhos aos sinais do GameState.

const START_DISTANCE := 8.0 ## metros de rua atrás da Paçoca no começo

@onready var _track: Node3D = $TrackManager
@onready var _player: Node3D = $Player


func _ready() -> void:
	_player.segment_entered.connect(_track.on_player_segment_entered)
	_player.start_on(_track.first_segment(), START_DISTANCE)
	if GameState.consume_resume():
		GameState.resume_run()
	elif GameState.consume_autostart():
		GameState.start_run()
	else:
		GameState.go_to_menu()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("jump") or GameState.menu_overlay:
		return
	match GameState.state:
		GameState.State.MENU:
			GameState.start_run()
			get_viewport().set_input_as_handled()
		GameState.State.GAME_OVER:
			get_viewport().set_input_as_handled()
			GameState.restart()
