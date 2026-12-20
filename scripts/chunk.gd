class_name Chunk
extends Node3D
## Trecho de 20 m da pista. A origem fica na borda mais próxima da câmera
## e o trecho se estende para -Z. O TrackManager move e recicla os trechos.

const LENGTH := 20.0
const COINS_PER_LINE := 5
const COIN_SPACING := 1.6 ## metros entre biscoitos
const COIN_LINE_CHANCE := 0.6 ## chance de uma fileira ganhar biscoitos

const OBSTACLE_SCENE := preload("res://scenes/Obstacle.tscn")
const COIN_SCENE := preload("res://scenes/Coin.tscn")

@onready var _items: Node3D = $Items


## Apaga o conteúdo antigo e sorteia novos obstáculos e biscoitos.
func build(generator: PatternGenerator, difficulty: float, empty: bool) -> void:
	for item in _items.get_children():
		item.queue_free()
	if empty:
		return

	var row_count := generator.rows_for_chunk(difficulty)
	for i in row_count:
		var z := -LENGTH * float(i + 1) / float(row_count + 1)
		var row := generator.make_row(difficulty)
		for lane in PatternGenerator.LANES:
			if row[lane] != PatternGenerator.Obstacle.NONE:
				_spawn_obstacle(row[lane], lane, z)
		var coin_lane := generator.free_lane(row)
		if coin_lane >= 0 and generator.rng.randf() < COIN_LINE_CHANCE:
			_spawn_coin_line(coin_lane, z)


func _spawn_obstacle(kind: int, lane: int, z: float) -> void:
	var obstacle := OBSTACLE_SCENE.instantiate()
	_items.add_child(obstacle)
	obstacle.position = Vector3(PatternGenerator.lane_x(lane), 0.0, z)
	obstacle.setup(kind)


func _spawn_coin_line(lane: int, center_z: float) -> void:
	var start_z := center_z + COIN_SPACING * (COINS_PER_LINE - 1) / 2.0
	for i in COINS_PER_LINE:
		var coin := COIN_SCENE.instantiate()
		_items.add_child(coin)
		coin.position = Vector3(PatternGenerator.lane_x(lane), 0.0, start_z - i * COIN_SPACING)
