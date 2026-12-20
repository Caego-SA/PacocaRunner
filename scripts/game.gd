extends Node3D
## Cena principal: começa a corrida e recomeça depois do fim.
## A Paçoca, a pista, a câmera e o HUD reagem sozinhos aos sinais do GameState.


func _ready() -> void:
	if GameState.consume_autostart():
		GameState.start_run()
	else:
		GameState.go_to_menu()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("jump"):
		return
	match GameState.state:
		GameState.State.MENU:
			GameState.start_run()
			get_viewport().set_input_as_handled()
		GameState.State.GAME_OVER:
			get_viewport().set_input_as_handled()
			GameState.restart()
