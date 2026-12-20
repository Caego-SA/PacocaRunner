extends Node3D
## Paçoca: troca de faixa, pulo, deslize e batida.
## Fica parada em Z; quem anda é a pista. A hitbox detecta obstáculos e biscoitos.

signal died

enum Mode { RUNNING, AIR, SLIDING, DEAD }

const LANE_CHANGE_SPEED := 14.0 ## quanto maior, mais rápida a troca de faixa
const JUMP_VELOCITY := 7.0 ## m/s para cima
const GRAVITY := 25.0 ## m/s²
const FAST_FALL_VELOCITY := -14.0 ## ao apertar deslizar no ar
const SLIDE_TIME := 0.7 ## segundos de barriga no chão
const HITBOX_SIZE := Vector3(0.7, 1.0, 1.2)
const SLIDE_HITBOX_SIZE := Vector3(0.7, 0.45, 1.2)
const SLIDE_SCALE := Vector3(1.15, 0.5, 1.1)
const LEAN_AMOUNT := 0.12 ## inclinação ao trocar de faixa
const BOB_HEIGHT := 0.08 ## pulinho da corrida
const BOB_SPEED := 1.6 ## passadas por metro percorrido

var lane := 1
var mode := Mode.RUNNING

var _vertical_speed := 0.0
var _slide_timer := 0.0
var _slide_after_landing := false

@onready var _visual: Node3D = $Visual
@onready var _hitbox: Area3D = $Hitbox
@onready var _hitbox_shape: CollisionShape3D = $Hitbox/Shape


func _ready() -> void:
	_hitbox.area_entered.connect(_on_area_entered)
	_set_slide_hitbox(false)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.state != GameState.State.RUNNING or mode == Mode.DEAD:
		return
	if event.is_action_pressed("move_left"):
		lane = maxi(lane - 1, 0)
	elif event.is_action_pressed("move_right"):
		lane = mini(lane + 1, PatternGenerator.LANES - 1)
	elif event.is_action_pressed("jump"):
		_jump()
	elif event.is_action_pressed("slide"):
		_slide()


func _physics_process(delta: float) -> void:
	if mode == Mode.DEAD or GameState.state != GameState.State.RUNNING:
		return

	var target_x := PatternGenerator.lane_x(lane)
	position.x = lerpf(position.x, target_x, minf(1.0, LANE_CHANGE_SPEED * delta))
	_visual.rotation.z = (position.x - target_x) * LEAN_AMOUNT

	match mode:
		Mode.AIR:
			_vertical_speed -= GRAVITY * delta
			position.y += _vertical_speed * delta
			if position.y <= 0.0:
				_land()
		Mode.SLIDING:
			_slide_timer -= delta
			if _slide_timer <= 0.0:
				_end_slide()
		Mode.RUNNING:
			_visual.position.y = absf(sin(GameState.distance * BOB_SPEED)) * BOB_HEIGHT


func _jump() -> void:
	if mode == Mode.AIR:
		return
	if mode == Mode.SLIDING:
		_end_slide()
	mode = Mode.AIR
	_vertical_speed = JUMP_VELOCITY
	_visual.position.y = 0.0


func _slide() -> void:
	if mode == Mode.AIR:
		_vertical_speed = FAST_FALL_VELOCITY
		_slide_after_landing = true
	elif mode == Mode.RUNNING:
		_start_slide()


func _land() -> void:
	position.y = 0.0
	_vertical_speed = 0.0
	mode = Mode.RUNNING
	if _slide_after_landing:
		_slide_after_landing = false
		_start_slide()


func _start_slide() -> void:
	mode = Mode.SLIDING
	_slide_timer = SLIDE_TIME
	_visual.position.y = 0.0
	_visual.scale = SLIDE_SCALE
	_set_slide_hitbox(true)


func _end_slide() -> void:
	mode = Mode.RUNNING
	_visual.scale = Vector3.ONE
	_set_slide_hitbox(false)


func _set_slide_hitbox(sliding: bool) -> void:
	var size := SLIDE_HITBOX_SIZE if sliding else HITBOX_SIZE
	var box := _hitbox_shape.shape as BoxShape3D
	box.size = size
	_hitbox_shape.position.y = size.y / 2.0


func _on_area_entered(area: Area3D) -> void:
	if mode == Mode.DEAD:
		return
	if area.is_in_group("obstacles"):
		_die()
	elif area.is_in_group("coins") and area.has_method("collect"):
		area.collect()


func _die() -> void:
	mode = Mode.DEAD
	_visual.scale = Vector3.ONE
	_visual.rotation.z = PI / 2.0 # tomba de lado (animação de verdade na Fase 3)
	_visual.position.y = 0.35
	died.emit()
	GameState.end_run()
