extends Node3D
## Monta a pista à frente da Paçoca encadeando segmentos (reta, rampa,
## curva, buraco) e apaga os que ficaram para trás.

const SEGMENT_SCENE := preload("res://scenes/TrackSegment.tscn")
const LOOKAHEAD := 170.0 ## metros de pista prontos à frente
const SAFE_SEGMENTS := 3 ## retas vazias no começo da corrida
const KEEP_BEHIND := 1 ## segmentos mantidos atrás da Paçoca

var _segments: Array[TrackSegment] = []
var _generator := PatternGenerator.new()
var _current: TrackSegment
var _net_turn := 0
var _height := 0.0
var _last_kind: int = PatternGenerator.Segment.STRAIGHT


func _ready() -> void:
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


func _fill_ahead() -> void:
	while _length_ahead() < LOOKAHEAD:
		var kind := _generator.next_segment_kind(_last_kind, _net_turn, _height, GameState.difficulty())
		_append(kind, false)


func _length_ahead() -> float:
	var total := 0.0
	var index := _segments.find(_current)
	for i in range(maxi(index, 0), _segments.size()):
		total += _segments[i].length
	return total


func _append(kind: int, empty: bool) -> void:
	var segment: TrackSegment = SEGMENT_SCENE.instantiate()
	add_child(segment)
	var start_offset := 0.0
	if not _segments.is_empty():
		var previous: TrackSegment = _segments[-1]
		segment.global_transform = previous.global_exit()
		previous.next = segment
		if previous.is_corner():
			start_offset = TrackSegment.ROAD_WIDTH / 2.0
	segment.setup(kind, start_offset, _generator, GameState.difficulty(), empty)
	_net_turn += segment.turn
	_height += segment.rise
	_last_kind = kind
	_segments.append(segment)


func _trim_behind() -> void:
	var index := _segments.find(_current)
	while index > KEEP_BEHIND:
		var old: TrackSegment = _segments.pop_front()
		old.queue_free()
		index -= 1
