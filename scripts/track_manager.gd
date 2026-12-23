extends Node3D
## Monta a pista à frente da Paçoca encadeando segmentos (reta, rampa,
## curva, buraco) e apaga os que ficaram para trás.

const SEGMENT_SCENE := preload("res://scenes/TrackSegment.tscn")
const LOOKAHEAD := 170.0 ## metros de pista prontos à frente
const SAFE_SEGMENTS := 3 ## retas vazias no começo da corrida
const KEEP_BEHIND := 1 ## segmentos mantidos atrás da Paçoca
## A palavra do desafio aparece quando faltam uns segundos até os portões.
const CHALLENGE_ANNOUNCE_TIME := 5.0
## Quantos segmentos anteriores o cenário de um novo segmento precisa respeitar.
const SCENERY_NEIGHBORS := 4
## Ao voltar do espaço, a rua fica livre por estes metros.
const RETURN_CLEARANCE := 30.0

var _segments: Array[TrackSegment] = []
var _generator := PatternGenerator.new()
var _word_bank := WordBank.new(_generator.rng)
## Segmentos com desafio que ainda não apareceram na tela.
var _pending_challenges: Array[TrackSegment] = []
var _current: TrackSegment
var _net_turn := 0
var _height := 0.0
var _last_kind: int = PatternGenerator.Segment.STRAIGHT
## Metros de pista já montados desde a largada (decide o cenário do próximo trecho).
var _track_length := 0.0
var _last_biome: int = PatternGenerator.Biome.TOWN
## Metros da largada a partir dos quais nasce a caçamba do portal (INF = nenhuma).
var _portal_distance := INF


func _ready() -> void:
	# depois de perder uma vida, a pista nova começa no ponto de volta
	_track_length = GameState.track_start
	_last_biome = PatternGenerator.biome_at(_track_length)
	_portal_distance = _generator.pick_portal_distance(_track_length)
	GameState.state_changed.connect(_on_state_changed)
	for i in SAFE_SEGMENTS:
		_append(PatternGenerator.Segment.STRAIGHT, true)
	_current = _segments[0]
	_fill_ahead()


func first_segment() -> TrackSegment:
	return _segments[0]


## Chamado quando a Paçoca entra em outro segmento.
func on_player_segment_entered(segment: TrackSegment) -> void:
	_current = segment
	_trim_behind()
	_fill_ahead()
	if segment.next:
		segment.next.start_carts()
	_announce_challenges()
	if segment.biome != GameState.biome:
		GameState.enter_biome(segment.biome)


## A Paçoca foi para a fase secreta (true) ou voltou (false): a cidade some e
## para no tempo, para ela voltar exatamente ao mesmo ponto.
func set_frozen(frozen: bool) -> void:
	visible = not frozen
	process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT


func clear_around(point: Vector3) -> void:
	for segment in _segments:
		segment.clear_obstacles(point, RETURN_CLEARANCE)


## A corrida começou ou voltou depois de perder uma vida: mostra a palavra dos
## portões que já estão perto.
func _on_state_changed(state: GameState.State) -> void:
	if state == GameState.State.RUNNING:
		_announce_challenges()


func _fill_ahead() -> void:
	while _length_ahead() < LOOKAHEAD:
		if PatternGenerator.biome_at(_track_length) != _last_biome and not PatternGenerator.is_corner(_last_kind):
			# entrada da floresta: reta vazia com o pórtico da trilha
			_append(PatternGenerator.Segment.STRAIGHT, true)
			continue
		if _is_portal_due():
			# sem esperar o sorteio: toda corrida pelo centro tem a sua caçamba
			_append(PatternGenerator.Segment.STRAIGHT, false)
			continue
		var climb := PatternGenerator.special_needs_climb(_height)
		var special_end := _track_length + TrackSegment.SPECIAL_LENGTH
		if climb:
			special_end += TrackSegment.RAMP_LENGTH + TrackSegment.STRAIGHT_LENGTH
		var same_biome := PatternGenerator.biome_at(_track_length) == PatternGenerator.biome_at(special_end)
		if _generator.roll_special(_last_kind, _track_length, same_biome):
			if climb:
				# pista baixa: sobe antes, para o trecho não ficar debaixo da água do fundo
				_append(PatternGenerator.Segment.RAMP_UP, false)
				_append(PatternGenerator.Segment.STRAIGHT, true)
			# barquinho ou tirolesa, e uma reta vazia para voltar a correr
			_append(PatternGenerator.Segment.SPECIAL, false)
			_append(PatternGenerator.Segment.STRAIGHT, true)
			continue
		var kind := _generator.next_segment_kind(_last_kind, _net_turn, _height, GameState.difficulty())
		var has_items := kind == PatternGenerator.Segment.STRAIGHT or PatternGenerator.is_curve(kind)
		var after_corner := PatternGenerator.is_corner(_last_kind)
		if has_items and _generator.roll_challenge(kind == PatternGenerator.Segment.STRAIGHT and not after_corner):
			_append(kind, false, _word_bank.pick())
			# reta vazia depois dos portões, para respirar antes do próximo obstáculo
			_append(PatternGenerator.Segment.STRAIGHT, true)
		else:
			_append(kind, false)


## Já é hora da caçamba do portal? Logo depois de uma curva fechada, espera a
## reta livre que vem ali.
func _is_portal_due() -> bool:
	return _track_length >= _portal_distance and not GameState.space_visited \
		and not PatternGenerator.is_corner(_last_kind) \
		and PatternGenerator.biome_at(_track_length) == PatternGenerator.Biome.CITY


func _length_ahead() -> float:
	var total := 0.0
	var index := _segments.find(_current)
	for i in range(maxi(index, 0), _segments.size()):
		total += _segments[i].length
	return total


func _append(kind: int, empty: bool, challenge: WordBank.Challenge = null) -> void:
	var segment: TrackSegment = SEGMENT_SCENE.instantiate()
	add_child(segment)
	var start_offset := 0.0
	if not _segments.is_empty():
		var previous: TrackSegment = _segments[-1]
		segment.global_transform = previous.global_exit()
		previous.next = segment
		if previous.is_corner():
			start_offset = TrackSegment.ROAD_WIDTH / 2.0
	segment.biome = PatternGenerator.biome_at(_track_length)
	segment.biome_entry = segment.biome != _last_biome
	# depois de curva fechada, uma reta sem obstáculos para a Paçoca se ajeitar
	segment.obstacle_free = PatternGenerator.is_corner(_last_kind)
	segment.has_portal = kind == PatternGenerator.Segment.STRAIGHT and not empty and challenge == null \
		and segment.biome == PatternGenerator.Biome.CITY and not segment.obstacle_free \
		and _track_length >= _portal_distance and not GameState.space_visited
	if segment.has_portal:
		_portal_distance = INF # uma caçamba só
	segment.neighbors.assign(_segments.slice(maxi(_segments.size() - SCENERY_NEIGHBORS, 0)))
	segment.setup(kind, start_offset, _generator, GameState.difficulty(), empty, challenge)
	if challenge:
		_pending_challenges.append(segment)
	_net_turn += segment.turn
	_height += segment.rise
	_last_kind = kind
	_last_biome = segment.biome
	_track_length += segment.length - start_offset
	_segments.append(segment)


func _trim_behind() -> void:
	var index := _segments.find(_current)
	while index > KEEP_BEHIND:
		var old: TrackSegment = _segments.pop_front()
		old.queue_free()
		index -= 1


## Mostra a palavra quando os portões estão a menos de CHALLENGE_ANNOUNCE_TIME
## segundos da Paçoca (contando do começo do segmento atual). Uma de cada vez:
## a próxima espera a Paçoca passar pelos portões da anterior.
func _announce_challenges() -> void:
	if GameState.state != GameState.State.RUNNING or GameState.challenge != null or GameState.in_space:
		return
	var index := _segments.find(_current)
	while not _pending_challenges.is_empty():
		var target: TrackSegment = _pending_challenges[0]
		var target_index := _segments.find(target)
		if target_index < 0:
			_pending_challenges.pop_front()
			continue
		var ahead := TrackSegment.GATE_DISTANCE
		for i in range(maxi(index, 0), target_index):
			ahead += _segments[i].length
		if target_index > index and ahead > GameState.move_speed() * CHALLENGE_ANNOUNCE_TIME:
			return
		_pending_challenges.pop_front()
		GameState.show_challenge(target.challenge)
		return
