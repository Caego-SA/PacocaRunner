extends Camera3D
## Câmera em terceira pessoa atrás da Paçoca. Acompanha as curvas e o
## relevo com suavização, abre o FOV com a velocidade e treme na batida.

@export var target: Node3D

const HEIGHT := 2.1
const DISTANCE := 3.9 ## metros atrás da Paçoca
const LOOK_HEIGHT := 0.5
const LOOK_AHEAD := 7.0 ## metros à frente da Paçoca
const YAW_SMOOTH := 6.0
const HEIGHT_SMOOTH := 4.0
const ROLL_FACTOR := 0.6 ## quanto da inclinação da pista a câmera acompanha
const ROLL_SMOOTH := 5.0
const BASE_FOV := 66.0
const MAX_FOV := 74.0
const BOOST_FOV := 12.0 ## a tela abre com a supervelocidade da cenoura
const ROLL_FOV := 6.0 ## e um pouco na cambalhota do super giro
const FOV_SMOOTH := 4.0
const LIFT_SMOOTH := 2.5 ## subida da câmera na tirolesa
const SHAKE_TIME := 0.35
const SHAKE_STRENGTH := 0.25
const STUMBLE_SHAKE := 0.12

var _yaw := 0.0
var _height := 0.0
var _roll := 0.0
var _lift := 0.0
var _shake_left := 0.0
var _shake_strength := SHAKE_STRENGTH
var _initialized := false


func _ready() -> void:
	GameState.run_ended.connect(_on_run_ended)
	GameState.life_lost.connect(_on_life_lost)
	GameState.stumbled.connect(_on_stumbled)


func _process(delta: float) -> void:
	if target == null:
		return
	var target_position := target.global_position
	if not _initialized:
		_yaw = target.global_rotation.y
		_height = target_position.y
		_initialized = true
	_yaw = lerp_angle(_yaw, target.global_rotation.y, minf(1.0, YAW_SMOOTH * delta))
	_height = lerpf(_height, target_position.y, minf(1.0, HEIGHT_SMOOTH * delta))

	var facing := Basis(Vector3.UP, _yaw)
	var anchor := Vector3(target_position.x, _height, target_position.z)
	var lift: float = target.camera_lift() if target.has_method("camera_lift") else 0.0
	_lift = lerpf(_lift, lift, minf(1.0, LIFT_SMOOTH * delta))
	global_position = anchor + facing * Vector3(0.0, HEIGHT + _lift, DISTANCE)
	look_at(anchor + facing * Vector3(0.0, LOOK_HEIGHT, -LOOK_AHEAD))
	_roll = lerpf(_roll, target.rotation.z * ROLL_FACTOR, minf(1.0, ROLL_SMOOTH * delta))
	rotate_object_local(Vector3.BACK, _roll)
	var target_fov := lerpf(BASE_FOV, MAX_FOV, GameState.difficulty())
	if GameState.is_boost_active():
		target_fov += BOOST_FOV
	if GameState.is_rolling():
		target_fov += ROLL_FOV
	fov = lerpf(fov, target_fov, minf(1.0, FOV_SMOOTH * delta))

	if _shake_left > 0.0:
		_shake_left -= delta
		var strength := _shake_strength * maxf(_shake_left, 0.0) / SHAKE_TIME
		h_offset = randf_range(-strength, strength)
		v_offset = randf_range(-strength, strength)
	else:
		h_offset = 0.0
		v_offset = 0.0


func _on_run_ended(_score: int, _is_record: bool, _reason: String) -> void:
	_shake_left = SHAKE_TIME
	_shake_strength = SHAKE_STRENGTH


func _on_life_lost(_reason: String, _lives_left: int) -> void:
	_shake_left = SHAKE_TIME
	_shake_strength = SHAKE_STRENGTH


func _on_stumbled() -> void:
	_shake_left = SHAKE_TIME
	_shake_strength = STUMBLE_SHAKE
