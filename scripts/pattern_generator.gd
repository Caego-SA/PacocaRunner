class_name PatternGenerator
extends RefCounted
## Sorteia os obstáculos de cada fileira da pista. Lógica pura, sem nós,
## para poder ser testada em tests/run_tests.gd.
##
## Regra principal: toda fileira tem pelo menos uma faixa passável
## (vazia, pulável ou deslizável).

enum Obstacle { NONE, LOW, HIGH, BLOCK, CART }

const LANES := 3
const LANE_WIDTH := 2.5 ## distância entre os centros das faixas, em metros

## Pesos do sorteio de cada tipo. O carrinho só aparece com dificuldade.
const WEIGHT_BLOCK := 0.4
const WEIGHT_LOW := 0.25
const WEIGHT_HIGH := 0.25
const WEIGHT_CART_MAX := 0.15

## Chance de 2 obstáculos na fileira (multiplicada pela dificuldade).
const TWO_OBSTACLES_CHANCE := 0.8
## Chance de 3 obstáculos na fileira (multiplicada pela dificuldade).
const THREE_OBSTACLES_CHANCE := 0.3
## Chance de 2 fileiras no mesmo trecho (multiplicada pela dificuldade).
const TWO_ROWS_CHANCE := 0.7

var rng := RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()


static func lane_x(lane: int) -> float:
	return (lane - 1) * LANE_WIDTH


static func is_passable(row: Array[int]) -> bool:
	for kind in row:
		if kind == Obstacle.NONE or kind == Obstacle.LOW or kind == Obstacle.HIGH:
			return true
	return false


## Quantas fileiras de obstáculos o próximo trecho terá (1 ou 2).
func rows_for_chunk(difficulty: float) -> int:
	return 2 if rng.randf() < difficulty * TWO_ROWS_CHANCE else 1


## Sorteia uma fileira: um tipo de Obstacle por faixa.
func make_row(difficulty: float) -> Array[int]:
	difficulty = clampf(difficulty, 0.0, 1.0)
	var row: Array[int] = []
	row.resize(LANES)
	row.fill(Obstacle.NONE)

	var count := 1
	var roll := rng.randf()
	if roll < difficulty * THREE_OBSTACLES_CHANCE:
		count = 3
	elif roll < difficulty * TWO_OBSTACLES_CHANCE:
		count = 2

	var lanes: Array[int] = [0, 1, 2]
	_shuffle(lanes)
	for i in count:
		row[lanes[i]] = _pick_kind(difficulty)

	# Com as 3 faixas ocupadas, garante uma saída pulável ou deslizável.
	if not is_passable(row):
		row[lanes[0]] = Obstacle.LOW if rng.randf() < 0.5 else Obstacle.HIGH
	return row


## Uma faixa vazia da fileira, sorteada, ou -1 se não houver.
func free_lane(row: Array[int]) -> int:
	var free: Array[int] = []
	for lane in LANES:
		if row[lane] == Obstacle.NONE:
			free.append(lane)
	if free.is_empty():
		return -1
	return free[rng.randi_range(0, free.size() - 1)]


func _pick_kind(difficulty: float) -> int:
	var cart_weight := WEIGHT_CART_MAX * difficulty
	var total := WEIGHT_BLOCK + WEIGHT_LOW + WEIGHT_HIGH + cart_weight
	var roll := rng.randf() * total
	if roll < WEIGHT_BLOCK:
		return Obstacle.BLOCK
	roll -= WEIGHT_BLOCK
	if roll < WEIGHT_LOW:
		return Obstacle.LOW
	roll -= WEIGHT_LOW
	if roll < WEIGHT_HIGH:
		return Obstacle.HIGH
	return Obstacle.CART


func _shuffle(values: Array[int]) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := values[i]
		values[i] = values[j]
		values[j] = tmp
