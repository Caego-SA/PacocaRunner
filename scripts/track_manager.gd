extends Node3D
## Mantém a pista infinita: move os trechos na direção da câmera na
## velocidade do GameState e recicla quem passou para o fim da fila.

const CHUNK_SCENE := preload("res://scenes/chunks/Chunk.tscn")
const ACTIVE_CHUNKS := 8
const SAFE_CHUNKS := 2 ## trechos vazios no começo da corrida
const FIRST_CHUNK_Z := 10.0 ## borda do primeiro trecho (atrás da Paçoca)
const RECYCLE_Z := 26.0 ## o trecho some quando sua borda passa daqui

var _chunks: Array[Chunk] = []
var _generator := PatternGenerator.new()


func _ready() -> void:
	for i in ACTIVE_CHUNKS:
		var chunk: Chunk = CHUNK_SCENE.instantiate()
		add_child(chunk)
		chunk.position.z = FIRST_CHUNK_Z - i * Chunk.LENGTH
		chunk.build(_generator, 0.0, i < SAFE_CHUNKS)
		_chunks.append(chunk)


func _physics_process(delta: float) -> void:
	if GameState.state != GameState.State.RUNNING:
		return
	var step := GameState.speed * delta
	for chunk in _chunks:
		chunk.position.z += step
	while _chunks[0].position.z > RECYCLE_Z:
		_recycle_front()


func _recycle_front() -> void:
	var chunk: Chunk = _chunks.pop_front()
	chunk.position.z = _chunks[-1].position.z - Chunk.LENGTH
	chunk.build(_generator, GameState.difficulty(), false)
	_chunks.append(chunk)
