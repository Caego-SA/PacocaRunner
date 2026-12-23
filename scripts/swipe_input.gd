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
var _finger := -1 ## índice do dedo que começou o gesto
var _start_time := 0.0


func _ready() -> void:
	GameState.state_changed.connect(_on_state_changed)


## Pausou ou bateu com o dedo na tela: o gesto pela metade não vale mais (na
## pausa, nem chega o aviso de que o dedo saiu).
func _on_state_changed(_state: GameState.State) -> void:
	_tracking = false


func _unhandled_input(event: InputEvent) -> void:
	# Só o toque conta. Os outros eventos que chegam no meio do gesto (o clique
	# de mouse que o Godot imita a partir do toque, o arrastar do dedo) não
	# podem cancelar o gesto: era isso que travava o controle no celular.
	var drag := event as InputEventScreenDrag
	if drag != null:
		_on_drag(drag)
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if GameState.state != GameState.State.RUNNING:
		_tracking = false
		return
	if touch.pressed:
		if _tracking:
			return # segundo dedo na tela: vale o gesto do primeiro
		_start = touch.position
		_start_time = Time.get_ticks_msec() / 1000.0
		_finger = touch.index
		_tracking = true
		return
	if not _tracking or touch.index != _finger:
		return
	_tracking = false
	if touch.canceled:
		return
	var delta := touch.position - _start
	if delta.length() < MIN_SWIPE:
		if Time.get_ticks_msec() / 1000.0 - _start_time <= MAX_TAP_TIME:
			_send("spin")
		return
	_send_swipe(delta)


## O gesto vale assim que o dedo anda o bastante, sem esperar soltar a tela.
func _on_drag(drag: InputEventScreenDrag) -> void:
	if not _tracking or drag.index != _finger or GameState.state != GameState.State.RUNNING:
		return
	var delta := drag.position - _start
	if delta.length() < MIN_SWIPE:
		return
	_tracking = false
	_send_swipe(delta)


func _send_swipe(delta: Vector2) -> void:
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
