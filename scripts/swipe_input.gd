extends Node
## Converte gestos de toque em ações do mapa de controles, para que o
## resto do jogo só trate ações (move_left, jump...). Deslizar para os lados
## troca de faixa, para cima pula, para baixo desliza e um toque rápido dá a
## cambalhota do super giro (quando a Paçoca pegou a maçã). Fora da corrida, os
## toques ficam para os botões do menu (Jogar, Loja, Álbum).

const MIN_SWIPE := 60.0 ## pixels para contar como deslizar
const MAX_TAP_TIME := 0.3 ## segundos: toque mais longo que isso não conta como toque rápido

var _start := Vector2.ZERO
var _tracking := false
var _start_time := 0.0


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or GameState.state != GameState.State.RUNNING:
		_tracking = false
		return
	if touch.pressed:
		_start = touch.position
		_start_time = Time.get_ticks_msec() / 1000.0
		_tracking = true
		return
	if not _tracking:
		return
	_tracking = false
	var delta := touch.position - _start
	if delta.length() < MIN_SWIPE:
		if Time.get_ticks_msec() / 1000.0 - _start_time <= MAX_TAP_TIME:
			_send("spin")
		return
	if absf(delta.x) > absf(delta.y):
		_send("move_right" if delta.x > 0.0 else "move_left")
	else:
		_send("slide" if delta.y > 0.0 else "jump")


func _send(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
