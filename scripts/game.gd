extends Node3D
## Cena principal: liga a Paçoca à pista, começa a corrida, continua depois de
## perder uma vida e recomeça depois do fim.
## A pista, a câmera, a carrocinha e o HUD reagem sozinhos aos sinais do GameState.

const START_DISTANCE := 8.0 ## metros de rua atrás da Paçoca no começo
const SPACE_TRACK_SCENE := preload("res://scenes/SpaceTrack.tscn")
const SPACE_HEIGHT := 2000.0 ## a pista do espaço fica bem longe da cidade

@onready var _track: Node3D = $TrackManager
@onready var _player: Node3D = $Player
var _space: SpaceTrack


func _ready() -> void:
	_player.segment_entered.connect(_track.on_player_segment_entered)
	_player.start_on(_track.first_segment(), START_DISTANCE)
	# a batida na caçamba vem de dentro da física: troca de pista no fim do quadro
	GameState.space_entered.connect(_enter_space, CONNECT_DEFERRED)
	GameState.space_left.connect(_leave_space)
	if GameState.consume_resume():
		GameState.resume_run()
	elif GameState.consume_autostart():
		GameState.start_run()
	else:
		GameState.go_to_menu()


## Fase secreta: a cidade fica guardada como está e a Paçoca vai para a pista
## do espaço.
func _enter_space() -> void:
	_space = SPACE_TRACK_SCENE.instantiate()
	_space.position = Vector3.UP * SPACE_HEIGHT
	add_child(_space)
	_track.set_frozen(true)
	_player.enter_space(_space)


func _leave_space() -> void:
	_player.leave_space()
	_track.set_frozen(false)
	_track.clear_around(_player.global_position)
	if _space:
		_space.queue_free()
		_space = null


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
