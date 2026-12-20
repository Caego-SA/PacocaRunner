extends Camera3D
## Câmera em terceira pessoa atrás da Paçoca. Segue a troca de faixa com
## suavização, abre o FOV com a velocidade e treme na batida.

@export var target: Node3D

const HEIGHT := 2.5
const DISTANCE := 4.0 ## metros atrás da Paçoca
const LOOK_HEIGHT := 0.8
const LOOK_AHEAD := 4.0 ## metros à frente da Paçoca
const FOLLOW_FACTOR := 0.7 ## quanto da troca de faixa a câmera acompanha
const FOLLOW_SPEED := 6.0
const BASE_FOV := 70.0
const MAX_FOV := 80.0
const SHAKE_TIME := 0.35
const SHAKE_STRENGTH := 0.25

var _shake_left := 0.0


func _ready() -> void:
	GameState.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	var goal_x := target.position.x * FOLLOW_FACTOR if target else 0.0
	var x := lerpf(position.x, goal_x, minf(1.0, FOLLOW_SPEED * delta))
	position = Vector3(x, HEIGHT, DISTANCE)
	look_at(Vector3(x, LOOK_HEIGHT, -LOOK_AHEAD))
	fov = lerpf(BASE_FOV, MAX_FOV, GameState.difficulty())

	if _shake_left > 0.0:
		_shake_left -= delta
		var strength := SHAKE_STRENGTH * maxf(_shake_left, 0.0) / SHAKE_TIME
		h_offset = randf_range(-strength, strength)
		v_offset = randf_range(-strength, strength)
	else:
		h_offset = 0.0
		v_offset = 0.0


func _on_run_ended(_score: int, _is_record: bool) -> void:
	_shake_left = SHAKE_TIME
