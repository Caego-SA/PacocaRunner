extends Node3D
## O homem da carrocinha, que persegue a Paçoca com a rede. Fica perto no começo da corrida e
## depois de cada tropeço; some ao longe quando a Paçoca corre sem errar.

@export var target: Node3D

const FAR_DISTANCE := 30.0
const NEAR_DISTANCE := 1.9 ## fica abaixo da linha de visão da câmera
const CAUGHT_DISTANCE := 0.9
const SIDE_OFFSET := 0.9 ## um pouco para o lado, para não esconder a Paçoca
const INTRO_TIME := 2.5 ## segundos de perseguição no começo da corrida
const APPROACH_SPEED := 4.0
const RETREAT_SPEED := 0.6
const HEIGHT_SMOOTH := 5.0

var _distance := NEAR_DISTANCE
var _height := 0.0


func _process(delta: float) -> void:
	if target == null:
		return
	var goal := FAR_DISTANCE
	if GameState.state == GameState.State.GAME_OVER and GameState.last_end_reason == "caught":
		goal = CAUGHT_DISTANCE
	elif GameState.state == GameState.State.MENU or GameState.run_time < INTRO_TIME \
			or GameState.time_since_stumble() < GameState.STUMBLE_WINDOW:
		goal = NEAR_DISTANCE
	var speed := APPROACH_SPEED if goal < _distance else RETREAT_SPEED
	_distance = lerpf(_distance, goal, minf(1.0, speed * delta))

	var behind := target.global_transform.basis.z
	var side := target.global_transform.basis.x
	var position_goal := target.global_position + behind * _distance + side * SIDE_OFFSET
	_height = lerpf(_height, position_goal.y, minf(1.0, HEIGHT_SMOOTH * delta))
	global_position = Vector3(position_goal.x, _height, position_goal.z)
	rotation = Vector3(0.0, target.global_rotation.y, 0.0)
	visible = _distance < FAR_DISTANCE - 2.0
