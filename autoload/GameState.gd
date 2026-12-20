extends Node
## Estado global da corrida: pontos, velocidade e fase do jogo.
## As outras partes reagem aos sinais; ninguém altera estes valores direto.

signal state_changed(new_state: State)
signal score_changed(score: int)
signal coins_changed(coins: int)
signal speed_changed(speed: float)
signal run_ended(final_score: int, is_record: bool, reason: String)
signal stumbled

enum State { MENU, RUNNING, PAUSED, GAME_OVER }

const START_SPEED := 10.0 ## m/s no início da corrida
const MAX_SPEED := 25.0 ## teto de velocidade
const ACCELERATION := 0.15 ## m/s ganhos por segundo
const COIN_SCORE := 10 ## pontos por biscoito
const STUMBLE_WINDOW := 8.0 ## dois tropeços dentro deste tempo = carrocinha pega

var state: State = State.MENU
var speed: float = START_SPEED
var distance: float = 0.0
var coins: int = 0
var score: int = 0
var run_time: float = 0.0
var last_end_reason: String = ""

var _autostart := false
var _last_stumble_time := -INF


func _process(delta: float) -> void:
	if state != State.RUNNING:
		return
	distance += speed * delta
	run_time += delta
	var new_speed := minf(speed + ACCELERATION * delta, MAX_SPEED)
	if not is_equal_approx(new_speed, speed):
		speed = new_speed
		speed_changed.emit(speed)
	_update_score()


## Dificuldade de 0 a 1, proporcional à velocidade atual.
func difficulty() -> float:
	return inverse_lerp(START_SPEED, MAX_SPEED, speed)


func go_to_menu() -> void:
	_reset()
	_set_state(State.MENU)


func start_run() -> void:
	_reset()
	_set_state(State.RUNNING)


## Recarrega a cena e começa a corrida direto, sem passar pelo menu.
func restart() -> void:
	_autostart = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func consume_autostart() -> bool:
	var value := _autostart
	_autostart = false
	return value


func add_coin() -> void:
	coins += 1
	coins_changed.emit(coins)
	_update_score()


## Registra um tropeço. Devolve true se foi o segundo dentro da janela
## (a carrocinha pegou a Paçoca).
func stumble() -> bool:
	var caught := time_since_stumble() < STUMBLE_WINDOW
	_last_stumble_time = run_time
	stumbled.emit()
	return caught


func time_since_stumble() -> float:
	return run_time - _last_stumble_time


## reason: "crash" (bateu), "wall" (não virou), "fall" (caiu no buraco), "caught" (carrocinha).
func end_run(reason: String = "crash") -> void:
	if state != State.RUNNING:
		return
	last_end_reason = reason
	_set_state(State.GAME_OVER)
	var is_record := SaveManager.submit_score(score)
	run_ended.emit(score, is_record, reason)


func toggle_pause() -> void:
	if state == State.RUNNING:
		_set_state(State.PAUSED)
	elif state == State.PAUSED:
		_set_state(State.RUNNING)


func _reset() -> void:
	speed = START_SPEED
	distance = 0.0
	coins = 0
	score = 0
	run_time = 0.0
	last_end_reason = ""
	_last_stumble_time = -INF
	speed_changed.emit(speed)
	coins_changed.emit(coins)
	score_changed.emit(score)


func _update_score() -> void:
	var new_score := int(distance) + coins * COIN_SCORE
	if new_score != score:
		score = new_score
		score_changed.emit(score)


func _set_state(new_state: State) -> void:
	state = new_state
	get_tree().paused = state == State.PAUSED
	state_changed.emit(state)
