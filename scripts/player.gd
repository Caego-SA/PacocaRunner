extends Node3D
## Paçoca: corre pelo caminho da pista, troca de faixa, pula, desliza,
## vira nas curvas fechadas, acompanha as curvas suaves inclinando junto,
## sobe e desce rampas e pode cair nos buracos.
## Com o super giro da maçã, cada toque faz uma cambalhota rápida para frente
## que destrói o obstáculo em que ela encostar.
## Na fase secreta ela corre por uma SpaceTrack, que sobe, desce e torce: a
## altura (_world_y) passa a ser contada a partir do piso, na direção do piso.
## A hitbox detecta obstáculos, biscoitos e o ímã; com o ímã ligado, o
## campo do ímã puxa os biscoitos próximos.

signal segment_entered(segment: TrackSegment)

enum Mode { RUNNING, AIR, SLIDING, DEAD }

const LANE_CHANGE_SPEED := 14.0 ## quanto maior, mais rápida a troca de faixa
const JUMP_VELOCITY := 7.0 ## m/s para cima
const GRAVITY := 25.0 ## m/s²
const FAST_FALL_VELOCITY := -14.0 ## ao apertar deslizar no ar
const SLIDE_TIME := 0.7 ## segundos de barriga no chão
const HITBOX_SIZE := Vector3(0.7, 1.0, 1.2)
const SLIDE_HITBOX_SIZE := Vector3(0.7, 0.45, 1.2)
const LEAN_AMOUNT := 0.12 ## inclinação ao trocar de faixa
const RUN_ANIM_SPEED_MIN := 1.0 ## velocidade da animação de corrida no começo
const RUN_ANIM_SPEED_MAX := 1.6 ## velocidade da animação na velocidade máxima
const ANIM_BLEND := 0.1 ## segundos de mistura entre animações
const ANIM_IDLE := &"idle"
const ANIM_RUN := &"run"
const ANIM_JUMP := &"jump"
const ANIM_SLIDE := &"slide"
const ANIM_CRASH := &"crash"
const ANIM_DAZED := &"dazed" ## sentada e tonta, em ciclo, depois da batida
const TURN_EARLY := 8.0 ## metros antes do centro da curva em que já dá para virar
const WALL_MARGIN := 0.6 ## distância da casa do fundo em que conta a batida
const YAW_SMOOTH := 12.0 ## suavização do giro na curva
const ROLL_SMOOTH := 8.0 ## suavização da inclinação lateral
const FALL_DEATH_DEPTH := 2.0 ## metros abaixo do piso do espaço para contar a queda (na rua, é a água)
const EDGE_TOLERANCE := 0.4 ## degrau máximo ao pousar na borda do canal
const SIDE_HIT_MARGIN := 0.5 ## distância lateral que separa raspão de batida de frente
## Batida: um pulinho para trás e cai sentada e tonta, sempre de costas para a câmera.
const KNOCK_TIME := 0.33 ## o mesmo tempo que a animação leva para encostar no chão
const KNOCK_BACK := 0.75 ## metros para trás, para não ficar dentro do obstáculo
const KNOCK_HOP := 0.45 ## altura do pulinho
const WATER_TOP := TrackSegment.WATER_THICKNESS / 2.0 - TrackSegment.WATER_DEPTH ## topo da água do canal, a partir da rua
const WATER_SINK := 0.15 ## no canal, senta com a água na barriga
const BACKDROP := preload("res://scripts/backdrop.gd")
## Buraco: ela mergulha até o fundo e aparece de novo com a cabeça para fora.
const PIT_FALL_DEPTH := -1.4 ## metros que a Paçoca afunda ao cair num buraco
const PIT_FALL_TIME := 0.35
const PIT_PEEK_DEPTH := -0.42
const PIT_PEEK_TIME := 0.3
const JUMP_PITCH_VARIATION := 0.05 ## variação do tom do som de pulo
const LANE_PITCH_VARIATION := 0.08
const HEAD_BONE := "head"
## Cambalhota do super giro: voltas completas para frente, girando em torno
## do meio do corpo, encolhida na pose do pulo.
const ROLL_TURNS := 2.0
const ROLL_PIVOT_HEIGHT := 0.45
const ROLL_POSE := 0.35
const ROLL_SQUASH := Vector3(1.0, 0.85, 0.9) ## vira uma bolinha enquanto rola
## Altura da roldana acima dos pés, na tirolesa (o cabo fica aí).
const ZIPLINE_GRIP := TrackSegment.ZIPLINE_HANG
## Na tirolesa a Paçoca fica no meio do pulo (patas encolhidas), parada.
const ZIPLINE_POSE := 0.35
## Na tirolesa a câmera sobe um pouco, para o cabo não passar rente a ela.
const ZIPLINE_CAMERA_LIFT := 1.4
## Prancha: balança de leve na água, vira o bico na troca de faixa e, na rampa,
## vai por cima da rua, com a inclinação dela.
const BOARD_BOB := 0.02 ## metros para cima e para baixo
const BOARD_BOB_SPEED := 3.4
const BOARD_ROCK := 0.025 ## radianos
const BOARD_YAW := 1.1 ## quanto o bico vira em relação à inclinação do corpo
const BOARD_HOP_TIME := 0.12 ## segundos para subir na prancha
## Anel de luz no piso, embaixo dela, na fase secreta (lá não tem sombra).
const HOVER_SIZE := 1.35
const HOVER_COLOR := Color(0.35, 0.95, 1.0, 0.7)
const HOVER_LIFT := 0.06

var segment: TrackSegment
var distance_on_segment := 0.0
var lane := 1
var lateral := 0.0
var mode := Mode.RUNNING

var _previous_lane := 1
var _turn_queued := false
var _vertical_speed := 0.0
var _world_y := 0.0
var _yaw := 0.0
var _roll := 0.0
var _slide_timer := 0.0
var _slide_after_landing := false
var _rolling := false
var _lean := 0.0
var _crash_tween: Tween
## Atravessando o canal com a cenoura: vai até o outro lado mesmo se ela acabar.
var _gliding := false
## Estava em cima do canal no último passo (para saber se bateu na borda dele).
var _over_canal := false

@onready var _visual: Node3D = $Visual
@onready var _animation: AnimationPlayer = $Visual/Model/AnimationPlayer
@onready var _hitbox: Area3D = $Hitbox
@onready var _hitbox_shape: CollisionShape3D = $Hitbox/Shape
@onready var _magnet_field: Area3D = $MagnetField
## Onde o adereço da loja fica preso: acompanha o osso da cabeça.
var _accessory_mount: Node3D
## Prancha e roldana dos trechos especiais (aparecem só enquanto ela usa).
var _board: Surfboard
var _pulley: Node3D
var _riding: StringName = &""
var _ride_time := 0.0 ## segundos em cima da prancha ou no cabo
## Pista da fase secreta, enquanto ela está lá, e o ponto da cidade para voltar.
var _space: SpaceTrack
var _city_distance := 0.0
var _city_lane := 1
var _hover: MeshInstance3D


func _ready() -> void:
	_hitbox.area_entered.connect(_on_area_entered)
	_magnet_field.area_entered.connect(_on_magnet_field_entered)
	GameState.magnet_changed.connect(_on_magnet_changed)
	GameState.state_changed.connect(_on_state_changed)
	GameState.speed_changed.connect(_on_speed_changed)
	_set_slide_hitbox(false)
	_animation.get_animation(ANIM_DAZED).loop_mode = Animation.LOOP_LINEAR
	_play(ANIM_IDLE)
	_build_accessory_mount()
	SaveManager.accessory_changed.connect(_wear)
	_wear(SaveManager.accessory)
	_board = Surfboard.new()
	_pulley = AccessoryKit.build_pulley(ZIPLINE_GRIP)
	for prop in [_board, _pulley]:
		prop.hide()
		add_child(prop)
	_hover = _build_hover()
	add_child(_hover)


## Coloca a Paçoca num segmento, alguns metros depois do começo.
func start_on(first: TrackSegment, start_distance: float = 0.0) -> void:
	segment = first
	distance_on_segment = start_distance
	lane = 1
	lateral = 0.0
	_world_y = first.ground_world_y(start_distance, 0.0)
	_yaw = first.global_rotation.y + first.path_yaw(start_distance)
	_apply_transform()
	segment_entered.emit(segment)


## Passa para a pista do espaço. O segmento da cidade fica guardado.
func enter_space(track: SpaceTrack) -> void:
	_city_distance = distance_on_segment
	_city_lane = lane
	_space = track
	_place(0.0, 1)


## Volta ao ponto da cidade em que estava quando acertou a caçamba.
func leave_space() -> void:
	_space = null
	_place(_city_distance, _city_lane)
	_play(ANIM_IDLE)


func is_in_space() -> bool:
	return _space != null


## Põe a Paçoca de pé na pista atual, correndo, sem nada pela metade.
func _place(distance: float, new_lane: int) -> void:
	_rolling = false
	_reset_visual()
	_set_slide_hitbox(false)
	mode = Mode.RUNNING
	distance_on_segment = distance
	lane = new_lane
	_previous_lane = lane
	lateral = PatternGenerator.lane_x(lane)
	_lean = 0.0
	_vertical_speed = 0.0
	_slide_after_landing = false
	_turn_queued = false
	_gliding = false
	_over_canal = false
	_hover.visible = _space != null
	if _space:
		_world_y = 0.0
	else:
		_world_y = segment.ground_world_y(distance, lateral)
		_yaw = segment.global_rotation.y + segment.path_yaw(distance)
		_roll = segment.path_roll(distance)
	_apply_transform()
	_play(ANIM_RUN)


## Ponto e orientação do piso embaixo da Paçoca, na fase secreta (câmera).
func space_ground() -> Transform3D:
	return _space.global_transform * _space.path.frame(distance_on_segment, lateral)


func _build_hover() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * HOVER_SIZE
	quad.orientation = PlaneMesh.FACE_Y
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/glow_disc.gdshader")
	material.set_shader_parameter("color", HOVER_COLOR)
	material.set_shader_parameter("ring", 0.6)
	var hover := MeshInstance3D.new()
	hover.mesh = quad
	hover.material_override = material
	hover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hover.hide()
	return hover


func _unhandled_input(event: InputEvent) -> void:
	if GameState.state != GameState.State.RUNNING or mode == Mode.DEAD:
		return
	if event.is_action_pressed("move_left"):
		_steer(-1)
	elif event.is_action_pressed("move_right"):
		_steer(1)
	elif _riding != &"":
		return # na prancha e na tirolesa só dá para trocar de faixa
	elif event.is_action_pressed("spin"):
		_start_roll()
	elif event.is_action_pressed("jump"):
		_jump()
	elif event.is_action_pressed("slide"):
		_slide()


func _physics_process(delta: float) -> void:
	if mode == Mode.DEAD or GameState.state != GameState.State.RUNNING or segment == null:
		return

	distance_on_segment += GameState.move_speed() * delta
	if not _advance_segment():
		return

	var target_x := PatternGenerator.lane_x(lane)
	lateral = lerpf(lateral, target_x, minf(1.0, LANE_CHANGE_SPEED * delta))
	_lean = (lateral - target_x) * LEAN_AMOUNT
	if not _rolling:
		_visual.rotation.z = _lean
	_update_vertical(delta)
	if mode == Mode.DEAD:
		return
	if _space:
		_update_roll()
		_apply_transform()
		return
	_update_ride()
	_update_roll()
	_update_board(delta)
	var target_yaw := segment.global_rotation.y + segment.path_yaw(distance_on_segment)
	_yaw = lerp_angle(_yaw, target_yaw, minf(1.0, YAW_SMOOTH * delta))
	_roll = lerpf(_roll, segment.path_roll(distance_on_segment), minf(1.0, ROLL_SMOOTH * delta))
	_apply_transform()
	_update_wake(delta)


## Passa para o próximo segmento quando chega ao fim do atual.
## Devolve false se a Paçoca bateu na casa do fundo da curva.
func _advance_segment() -> bool:
	if _space:
		if distance_on_segment >= SpacePath.LENGTH:
			GameState.finish_space()
			return false
		return true
	if segment.is_corner():
		# com a cenoura a Paçoca vira sozinha
		var boosting := GameState.is_boost_active()
		if (_turn_queued or boosting) and distance_on_segment >= segment.length:
			_turn()
		elif distance_on_segment >= segment.wall_distance() - WALL_MARGIN:
			_die("wall")
			return false
		return true
	while distance_on_segment >= segment.length and segment.next:
		distance_on_segment -= segment.length
		segment = segment.next
		_turn_queued = false
		segment_entered.emit(segment)
	return true


func _update_vertical(delta: float) -> void:
	var ground := _ground_height()
	var base := 0.0 if _space else segment.global_position.y
	var over_canal := is_nan(ground)
	_gliding = over_canal and (GameState.is_boost_active() or _gliding)
	if _gliding:
		# com a cenoura a Paçoca passa voando por cima do canal
		ground = base
	match mode:
		Mode.RUNNING, Mode.SLIDING:
			if is_nan(ground):
				if mode == Mode.SLIDING:
					_end_slide()
				mode = Mode.AIR
				_vertical_speed = 0.0
			else:
				_world_y = ground
				if mode == Mode.SLIDING:
					_slide_timer -= delta
					if _slide_timer <= 0.0:
						_end_slide()
		Mode.AIR:
			_vertical_speed -= GRAVITY * delta
			_world_y += _vertical_speed * delta
			if is_nan(ground):
				if _world_y < base + (-FALL_DEATH_DEPTH if _space else WATER_TOP):
					_die("space" if _space else "fall")
			elif _world_y <= ground:
				# o degrau só mata na borda do canal: na rampa é só pousar
				if _over_canal and ground - _world_y > EDGE_TOLERANCE:
					_die("space" if _space else "fall")
				else:
					_land(ground)
	_over_canal = over_canal


## Altura do piso embaixo dela, ou NAN em cima de um buraco: no mundo, na
## cidade; a partir do próprio piso, no espaço.
func _ground_height() -> float:
	if _space:
		return NAN if _space.path.is_missing(distance_on_segment, lateral) else 0.0
	return segment.ground_world_y(distance_on_segment, lateral)


func _apply_transform() -> void:
	if _space:
		global_transform = space_ground().translated_local(Vector3(0.0, _world_y, 0.0))
		_hover.position.y = HOVER_LIFT - _world_y
		return
	var point := segment.path_point(distance_on_segment, lateral)
	global_position = Vector3(point.x, _world_y, point.z)
	rotation = Vector3(0.0, _yaw, _roll)


func _steer(direction: int) -> void:
	if _can_turn(direction):
		_turn_queued = true
		AudioManager.play(&"lane")
		if distance_on_segment >= segment.length:
			_turn()
		return
	_previous_lane = lane
	lane = clampi(lane + direction, 0, PatternGenerator.LANES - 1)
	if lane != _previous_lane:
		AudioManager.play(&"lane", LANE_PITCH_VARIATION)


func _can_turn(direction: int) -> bool:
	return _space == null and segment.is_corner() and segment.turn == direction and not _turn_queued \
		and distance_on_segment >= segment.length - TURN_EARLY


## Muda para o segmento depois da curva, convertendo a posição para o novo eixo.
func _turn() -> void:
	var next := segment.next
	if next == null:
		return
	var here := segment.path_point(distance_on_segment, lateral)
	var local := next.to_local(here)
	distance_on_segment = -local.z
	var max_x := PatternGenerator.lane_x(PatternGenerator.LANES - 1)
	lateral = clampf(local.x, -max_x, max_x)
	lane = clampi(roundi(lateral / PatternGenerator.LANE_WIDTH) + 1, 0, PatternGenerator.LANES - 1)
	_previous_lane = lane
	_turn_queued = false
	segment = next
	segment_entered.emit(segment)


func _jump() -> void:
	if mode == Mode.AIR:
		return
	if mode == Mode.SLIDING:
		_end_slide()
	mode = Mode.AIR
	_vertical_speed = JUMP_VELOCITY
	_play(ANIM_JUMP)
	AudioManager.play(&"jump", JUMP_PITCH_VARIATION)


func _slide() -> void:
	if mode == Mode.AIR:
		_vertical_speed = minf(_vertical_speed, FAST_FALL_VELOCITY)
		_slide_after_landing = true
	elif mode == Mode.RUNNING:
		_start_slide()


func _land(ground: float) -> void:
	_world_y = ground
	_vertical_speed = 0.0
	mode = Mode.RUNNING
	_riding = &"" # caiu na prancha ou no cabo: _update_ride põe a pose de novo
	if _slide_after_landing:
		_slide_after_landing = false
		_start_slide()
	elif not _rolling: # rolando, ela continua encolhida até a cambalhota acabar
		_play(ANIM_RUN)


func _start_slide() -> void:
	mode = Mode.SLIDING
	_slide_timer = SLIDE_TIME
	_play(ANIM_SLIDE)
	AudioManager.play(&"slide")
	_set_slide_hitbox(true)


func _end_slide() -> void:
	mode = Mode.RUNNING
	_play(ANIM_RUN)
	_set_slide_hitbox(false)


func _set_slide_hitbox(sliding: bool) -> void:
	var size := SLIDE_HITBOX_SIZE if sliding else HITBOX_SIZE
	var box := _hitbox_shape.shape as BoxShape3D
	box.size = size
	_hitbox_shape.position.y = size.y / 2.0


func _on_area_entered(area: Area3D) -> void:
	if mode == Mode.DEAD:
		return
	if area.is_in_group("obstacles") and area.get("is_portal") and GameState.enter_space():
		# a caçamba do portal: a Game.tscn leva a Paçoca para o espaço
		area.smash()
	elif GameState.is_boost_active() and (area.is_in_group("obstacles") or area.is_in_group("gates")):
		_boost_through(area)
	elif _rolling and area.is_in_group("obstacles"):
		# a cambalhota do super giro destrói o obstáculo (o buraco ela passa rolando)
		_boost_through(area)
	elif area.is_in_group("obstacles"):
		var obstacle_x := PatternGenerator.lane_x(area.lane)
		if absf(lateral - obstacle_x) > SIDE_HIT_MARGIN and lane != _previous_lane:
			_stumble(area.lane)
		elif GameState.try_shield():
			# o escudo quebra no lugar da Paçoca
			_boost_through(area)
		elif area.kind == PatternGenerator.Obstacle.PIT:
			_fall_into_pit(area.global_position)
		else:
			_die("crash")
	elif area.is_in_group("gates"):
		# só o portão da faixa da Paçoca conta; o errado a segura (ou o escudo)
		if not area.resolve(lane):
			if GameState.try_shield():
				area.break_open(lane)
			else:
				_die("wrong")
	elif area.is_in_group("coins") and area.has_method("collect"):
		area.collect()
	elif area.is_in_group("magnets") and area.has_method("collect"):
		area.collect()
	elif area.is_in_group("carrots") and area.has_method("collect"):
		area.collect()
	elif area.is_in_group("apples") and area.has_method("collect"):
		area.collect()
	elif area.is_in_group("shields") and area.has_method("collect"):
		area.collect()


## Com a cenoura nada segura a Paçoca: obstáculos voam longe e o portão
## da faixa dela abre (a resposta conta do mesmo jeito, certa ou errada).
func _boost_through(area: Area3D) -> void:
	if area.is_in_group("gates"):
		area.resolve(lane, true)
	elif area.has_method("smash"):
		area.smash()


func _on_magnet_changed(active: bool) -> void:
	# pode vir de dentro de um sinal de física, então muda no fim do quadro
	_magnet_field.set_deferred("monitoring", active)


func _on_magnet_field_entered(area: Area3D) -> void:
	if mode != Mode.DEAD and area.is_in_group("coins") and area.has_method("attract"):
		area.attract(self)


## Raspão de lado: fica na faixa do lado do obstáculo em que ela está (nunca
## dentro dele) e perde um pouco de velocidade.
func _stumble(obstacle_lane: int) -> void:
	var side := 1 if lateral > PatternGenerator.lane_x(obstacle_lane) else -1
	lane = clampi(obstacle_lane + side, 0, PatternGenerator.LANES - 1)
	_previous_lane = lane
	GameState.stumble()


## Toque com o super giro ligado: começa a cambalhota (o GameState decide se pode).
func _start_roll() -> void:
	if not GameState.start_roll():
		return
	_rolling = true
	if mode == Mode.SLIDING:
		_end_slide()
	_play(ANIM_JUMP)
	_animation.seek(_animation.current_animation_length * ROLL_POSE, true)
	_animation.speed_scale = 0.0


## Gira o corpo para frente enquanto a cambalhota dura e desfaz no fim.
func _update_roll() -> void:
	if not _rolling:
		return
	if not GameState.is_rolling() or _riding != &"":
		_end_roll()
		return
	var t := GameState.roll_progress()
	# começa e termina mais devagar, para emendar com a corrida
	var angle := -TAU * ROLL_TURNS * smoothstep(0.0, 1.0, t)
	var pivot := Vector3(0.0, ROLL_PIVOT_HEIGHT, 0.0)
	var squash := Vector3.ONE.lerp(ROLL_SQUASH, sin(t * PI))
	var spin := Basis(Vector3.RIGHT, angle) * Basis.from_scale(squash)
	_visual.basis = Basis(Vector3.BACK, _lean) * spin
	_visual.position = pivot - _visual.basis * pivot


func _end_roll() -> void:
	_rolling = false
	_reset_visual()
	if mode == Mode.RUNNING:
		_play(ANIM_RUN)
	elif mode == Mode.AIR:
		_play(ANIM_JUMP)


func _reset_visual() -> void:
	if _crash_tween:
		_crash_tween.kill()
		_crash_tween = null
	_visual.transform = Transform3D.IDENTITY


func _die(reason: String) -> void:
	# na queda, a altura deste passo ainda não chegou ao nó, e o pouso é medido a partir dele
	_apply_transform()
	_start_crash()
	var landing := _crash_landing(reason)
	# na tirolesa ela continua pendurada, sem o pulinho
	var hop := 0.0 if _riding == &"zipline" else KNOCK_HOP
	# o nó já vai para a altura do chão, para a câmera descer junto; o corpo
	# começa de onde estava e cai até lá
	var start := Vector3.UP * -landing.y
	_world_y += landing.y
	landing.y = 0.0
	if _riding == &"boat":
		# cai sentada na prancha, que para reta na altura em que boiava
		landing.y = _board.position.y
		_board.basis = Basis.IDENTITY
	_apply_transform()
	_visual.position = start
	_crash_tween = create_tween()
	_crash_tween.tween_method(_knock.bind(start, landing, hop), 0.0, 1.0, KNOCK_TIME)
	GameState.end_run(reason)


## Pisou no buraco: some para dentro dele e depois põe a cabeça para fora.
func _fall_into_pit(pit_position: Vector3) -> void:
	_start_crash()
	var pit := to_local(pit_position)
	var bottom := Vector3(pit.x, pit.y + PIT_FALL_DEPTH, pit.z)
	var peek := Vector3(pit.x, pit.y + PIT_PEEK_DEPTH, pit.z)
	_crash_tween = create_tween()
	_crash_tween.tween_property(_visual, "position:y", bottom.y, PIT_FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_crash_tween.parallel().tween_property(_visual, "position:x", bottom.x, PIT_FALL_TIME)
	_crash_tween.parallel().tween_property(_visual, "position:z", bottom.z, PIT_FALL_TIME)
	_crash_tween.tween_property(_visual, "position", peek, PIT_PEEK_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	GameState.end_run("pit")


## Para tudo e começa a animação da batida, que emenda na de tonta.
func _start_crash() -> void:
	_rolling = false
	_reset_visual()
	mode = Mode.DEAD
	_play(ANIM_CRASH)
	_animation.queue(ANIM_DAZED)


## Onde ela cai sentada, no espaço da Paçoca: um pouco para trás e no chão,
## mesmo se bateu no meio de um pulo.
func _crash_landing(reason: String) -> Vector3:
	if _riding != &"":
		return Vector3.ZERO # fica na prancha ou pendurada na tirolesa
	var back := maxf(0.0, distance_on_segment - KNOCK_BACK)
	if _space:
		if reason == "space" or _space.path.is_missing(back, lateral):
			return Vector3.ZERO # caiu para fora da pista: não tem piso embaixo
		return to_local(_space.global_transform * _space.path.frame(back, lateral).origin)
	var point := segment.path_point(back, lateral)
	point.y = segment.ground_world_y(back, lateral)
	if is_nan(point.y) or reason == "fall":
		# nos trechos baixos, a água do fundo do cenário cobre a do canal
		point.y = maxf(segment.global_position.y + WATER_TOP, BACKDROP.RIVER_LEVEL) - WATER_SINK
	return to_local(point)


## Um instante do pulinho da batida (t de 0 a 1).
func _knock(t: float, start: Vector3, landing: Vector3, hop: float) -> void:
	_visual.position = start.lerp(landing, t) + Vector3.UP * hop * 4.0 * t * (1.0 - t)


func _play(animation: StringName) -> void:
	_animation.play(animation, ANIM_BLEND)
	_animation.speed_scale = _run_anim_speed() if animation == ANIM_RUN else 1.0


func _run_anim_speed() -> float:
	return lerpf(RUN_ANIM_SPEED_MIN, RUN_ANIM_SPEED_MAX, GameState.difficulty())


func _on_state_changed(state: GameState.State) -> void:
	match state:
		GameState.State.MENU:
			_play(ANIM_IDLE)
		GameState.State.RUNNING:
			if mode == Mode.RUNNING and _animation.current_animation != ANIM_RUN:
				_play(ANIM_RUN)


func _on_speed_changed(_speed: float) -> void:
	if _animation.current_animation == ANIM_RUN:
		_animation.speed_scale = _run_anim_speed()


## Prende um nó ao osso da cabeça, com o espaço do modelo em repouso, para os
## adereços do AccessoryKit acompanharem a cabeça nas animações.
func _build_accessory_mount() -> void:
	var skeletons := _visual.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	var bone := skeleton.find_bone(HEAD_BONE)
	if bone < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = HEAD_BONE
	skeleton.add_child(attachment)
	_accessory_mount = Node3D.new()
	_accessory_mount.transform = skeleton.get_bone_global_rest(bone).affine_inverse()
	attachment.add_child(_accessory_mount)


func _wear(id: StringName) -> void:
	if _accessory_mount == null:
		return
	for child in _accessory_mount.get_children():
		child.queue_free()
	if id != &"":
		_accessory_mount.add_child(AccessoryKit.build(id))


## Quanto a câmera sobe acima do normal (só na tirolesa).
func camera_lift() -> float:
	return ZIPLINE_CAMERA_LIFT if _riding == &"zipline" else 0.0


## Liga a prancha ou a roldana enquanto a Paçoca está no trecho especial.
func _update_ride() -> void:
	var ride := segment.ride() if segment.is_riding(distance_on_segment) else &""
	if ride == _riding:
		return
	_riding = ride
	_board.visible = ride == &"boat"
	_ride_time = 0.0
	if not _rolling:
		_reset_visual()
	_pulley.visible = ride == &"zipline"
	if mode == Mode.SLIDING:
		_end_slide()
	match ride:
		&"zipline":
			_play(ANIM_JUMP)
			_animation.seek(_animation.current_animation_length * ZIPLINE_POSE, true)
			_animation.speed_scale = 0.0
		&"boat":
			_play(ANIM_IDLE)
		_:
			if mode == Mode.RUNNING:
				_play(ANIM_RUN)


## Prancha e Paçoca se mexem juntas: balanço, bico na troca de faixa e a
## inclinação da rampa. No ar, a prancha espera por ela na água.
func _update_board(delta: float) -> void:
	if _riding == &"boat":
		_ride_time += delta
		var on_ramp := segment.board_ramp(distance_on_segment)
		var float_amount := 1.0 - on_ramp
		var swing := _ride_time * BOARD_BOB_SPEED
		var pitch := segment.special_slope(distance_on_segment) + sin(swing * 0.8) * BOARD_ROCK * float_amount
		var tilt := _lean + sin(swing * 0.6) * BOARD_ROCK * float_amount
		var height := on_ramp * Surfboard.THICKNESS + (sin(swing) * BOARD_BOB + _canal_water_y() - _canal_top()) * float_amount
		var pose := Transform3D(Basis.from_euler(Vector3(pitch, _lean * BOARD_YAW, tilt)), Vector3.UP * height)
		_board.transform = pose.translated(Vector3.UP * (segment.ground_world_y(distance_on_segment, lateral) - _world_y))
		pose.origin.y *= minf(1.0, _ride_time / BOARD_HOP_TIME)
		_visual.transform = pose


## A espuma fica na água, embaixo da prancha: só depois de a Paçoca andar.
func _update_wake(delta: float) -> void:
	var on_water := _riding == &"boat" and segment.is_on_water(distance_on_segment)
	_board.update_wake(on_water, _canal_water_y() if on_water else 0.0, GameState.move_speed() * delta)


## Topo da água do canal, no mundo.
func _canal_top() -> float:
	return segment.global_position.y + TrackSegment.CANAL_WATER_TOP


## Altura da água que se vê: nos trechos baixos, a do rio do fundo cobre a do canal.
func _canal_water_y() -> float:
	return maxf(_canal_top(), BACKDROP.RIVER_LEVEL)
