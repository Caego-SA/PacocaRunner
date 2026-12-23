class_name PatternGenerator
extends RefCounted
## Sorteia os obstáculos de cada fileira da pista. Lógica pura, sem nós,
## para poder ser testada em tests/run_tests.gd.
##
## Regra principal: toda fileira tem pelo menos uma faixa passável
## (vazia, pulável ou deslizável).

## PIT: buraco no chão de uma faixa só (pular por cima).
enum Obstacle { NONE, LOW, HIGH, BLOCK, CART, PIT }
## SPECIAL: trecho especial (prancha no canal do calçadão, tirolesa na floresta).
enum Segment { STRAIGHT, RAMP_UP, RAMP_DOWN, CORNER_LEFT, CORNER_RIGHT, GAP, CURVE_LEFT, CURVE_RIGHT, SPECIAL }

const LANES := 3
## Cenários: o calçadão do rio no começo, depois de FOREST_DISTANCE metros a
## estrada de terra na floresta até a cachoeira do Piraí e, quando a floresta
## acaba (CITY_DISTANCE), o centro da cidade à noite, cheio de prédios. Depois
## do centro (RAIN_DISTANCE), de volta ao calçadão do rio, só que com chuva.
## SPACE é a fase secreta: só se chega pela caçamba com o portal, no centro.
enum Biome { TOWN, FOREST, CITY, TOWN_RAIN, SPACE }
const FOREST_DISTANCE := 800.0
const CITY_DISTANCE := 1600.0
const RAIN_DISTANCE := 2400.0
## Trecho do centro em que pode nascer a caçamba com o portal da fase secreta.
const PORTAL_MIN_DISTANCE := 1680.0
const PORTAL_MAX_DISTANCE := 2050.0
const LANE_WIDTH := 2.5 ## distância entre os centros das faixas, em metros

## Pesos do sorteio de cada tipo. O carrinho só aparece com dificuldade.
const WEIGHT_BLOCK := 0.4
const WEIGHT_LOW := 0.25
const WEIGHT_HIGH := 0.25
const WEIGHT_PIT := 0.2
const WEIGHT_CART_MAX := 0.15

## Chance de 2 obstáculos na fileira (multiplicada pela dificuldade).
const TWO_OBSTACLES_CHANCE := 0.8
## Chance de 3 obstáculos na fileira (multiplicada pela dificuldade).
const THREE_OBSTACLES_CHANCE := 0.3
## Chance de 2 fileiras no mesmo trecho (multiplicada pela dificuldade).
const TWO_ROWS_CHANCE := 0.7

## Pesos do sorteio de segmentos da pista.
const SEGMENT_WEIGHT_STRAIGHT := 0.45
const SEGMENT_WEIGHT_RAMP := 0.1 ## cada direção
const SEGMENT_WEIGHT_CORNER := 0.1 ## cada lado
const SEGMENT_WEIGHT_CURVE := 0.12 ## cada lado
const SEGMENT_WEIGHT_GAP_MIN := 0.05
const SEGMENT_WEIGHT_GAP_MAX := 0.15
const RAMP_RISE := 3.0 ## metros que uma rampa sobe ou desce
const MIN_HEIGHT := -3.0 ## altura mínima da pista em relação ao início
const MAX_HEIGHT := 9.0 ## altura máxima da pista em relação ao início
## Curvas medidas em passos de 45°: a curva fechada (90°) vale 2 passos e a
## suave (45°) vale 1. A soma fica entre -2 e 2 (no máximo 90° para cada
## lado da direção inicial), então a pista nunca volta e não se cruza.
const MAX_NET_TURN := 2

## Cenoura (supervelocidade): no máximo uma a cada CARROT_MIN_GAP trechos com itens.
const CARROT_MIN_GAP := 8
const CARROT_CHANCE := 0.12
## Maçã (super giro): no máximo uma a cada APPLE_MIN_GAP trechos com itens.
const APPLE_MIN_GAP := 7
const APPLE_CHANCE := 0.14
## Escudo na pista: raro, porque fica guardado e custa caro na loja. No máximo
## um a cada SHIELD_MIN_GAP trechos com itens.
const SHIELD_MIN_GAP := 6
const SHIELD_CHANCE := 0.2
## Ímã de petiscos: no máximo um a cada MAGNET_MIN_GAP trechos com itens.
const MAGNET_MIN_GAP := 6
const MAGNET_CHANCE := 0.15 ## chance por trecho depois do intervalo mínimo
## Desafio de ortografia: o primeiro cedo, depois no máximo um a cada
## CHALLENGE_MIN_GAP trechos com itens.
const CHALLENGE_FIRST_GAP := 2
const CHALLENGE_MIN_GAP := 5
const CHALLENGE_CHANCE := 0.5 ## chance por reta depois do intervalo mínimo

## Trecho especial: só depois de SPECIAL_FIRST_DISTANCE metros, depois de uma
## reta, e no máximo um a cada SPECIAL_MIN_GAP trechos.
const SPECIAL_FIRST_DISTANCE := 250.0
const SPECIAL_MIN_GAP := 12
const SPECIAL_CHANCE := 0.3
## Altura mínima da pista para um trecho especial. A tirolesa e o canal descem
## abaixo da rua: mais baixo que isso, a água do fundo (Backdrop.RIVER_LEVEL)
## cobriria a Paçoca, as colmeias e os caixotes.
const SPECIAL_MIN_HEIGHT := 0.0

var rng := RandomNumberGenerator.new()

var _chunks_since_magnet := 0
var _chunks_since_carrot := 0
var _chunks_since_apple := 0
var _chunks_since_shield := 0
var _chunks_since_special := 0
var _chunks_since_challenge := CHALLENGE_MIN_GAP - CHALLENGE_FIRST_GAP


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()


static func lane_x(lane: int) -> float:
	return (lane - 1) * LANE_WIDTH


static func is_passable(row: Array[int]) -> bool:
	for kind in row:
		if kind == Obstacle.NONE or kind == Obstacle.HIGH or is_jumpable(kind):
			return true
	return false


## Obstáculos que se passam pulando: o cavalete e o buraco.
static func is_jumpable(kind: int) -> bool:
	return kind == Obstacle.LOW or kind == Obstacle.PIT


## Lado da curva: -1 esquerda, 1 direita, 0 sem curva.
static func segment_turn(kind: int) -> int:
	if kind == Segment.CORNER_LEFT or kind == Segment.CURVE_LEFT:
		return -1
	if kind == Segment.CORNER_RIGHT or kind == Segment.CURVE_RIGHT:
		return 1
	return 0


## Quanto o segmento gira a pista, em passos de 45° (negativo = esquerda).
static func segment_turn_steps(kind: int) -> int:
	if is_corner(kind):
		return segment_turn(kind) * 2
	return segment_turn(kind)


## Peças e pista de um cenário: o calçadão com chuva usa as do calçadão.
static func scenery_of(biome: int) -> int:
	return Biome.TOWN if biome == Biome.TOWN_RAIN else biome


## O cenário tem chuva (céu nublado, rua molhada, pingos na tela)?
static func is_rainy(biome: int) -> bool:
	return biome == Biome.TOWN_RAIN


## Cenário de um trecho que começa a `distance` metros da largada.
static func biome_at(distance: float) -> int:
	if distance >= RAIN_DISTANCE:
		return Biome.TOWN_RAIN
	if distance >= CITY_DISTANCE:
		return Biome.CITY
	return Biome.FOREST if distance >= FOREST_DISTANCE else Biome.TOWN


static func segment_rise(kind: int) -> float:
	if kind == Segment.RAMP_UP:
		return RAMP_RISE
	if kind == Segment.RAMP_DOWN:
		return -RAMP_RISE
	return 0.0


static func is_corner(kind: int) -> bool:
	return kind == Segment.CORNER_LEFT or kind == Segment.CORNER_RIGHT


static func is_curve(kind: int) -> bool:
	return kind == Segment.CURVE_LEFT or kind == Segment.CURVE_RIGHT


## Sorteia o próximo segmento da pista respeitando as regras:
## depois de curva fechada vem reta; buraco só depois de reta; altura e curvas limitadas.
## net_turn é a soma de segment_turn_steps() dos segmentos anteriores.
func next_segment_kind(previous: int, net_turn: int, height: float, difficulty: float) -> int:
	if is_corner(previous):
		return Segment.STRAIGHT
	difficulty = clampf(difficulty, 0.0, 1.0)
	var kinds: Array[int] = [Segment.STRAIGHT]
	var weights: Array[float] = [SEGMENT_WEIGHT_STRAIGHT]
	if height + RAMP_RISE <= MAX_HEIGHT:
		kinds.append(Segment.RAMP_UP)
		weights.append(SEGMENT_WEIGHT_RAMP)
	if height - RAMP_RISE >= MIN_HEIGHT:
		kinds.append(Segment.RAMP_DOWN)
		weights.append(SEGMENT_WEIGHT_RAMP)
	for kind in [Segment.CORNER_LEFT, Segment.CORNER_RIGHT, Segment.CURVE_LEFT, Segment.CURVE_RIGHT]:
		if absi(net_turn + segment_turn_steps(kind)) <= MAX_NET_TURN:
			kinds.append(kind)
			weights.append(SEGMENT_WEIGHT_CORNER if is_corner(kind) else SEGMENT_WEIGHT_CURVE)
	if previous == Segment.STRAIGHT:
		kinds.append(Segment.GAP)
		weights.append(lerpf(SEGMENT_WEIGHT_GAP_MIN, SEGMENT_WEIGHT_GAP_MAX, difficulty))

	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	for i in kinds.size():
		if roll < weights[i]:
			return kinds[i]
		roll -= weights[i]
	return kinds[-1]


## Quantas fileiras de obstáculos o próximo trecho terá (1 ou 2).
func rows_for_chunk(difficulty: float) -> int:
	return 2 if rng.randf() < difficulty * TWO_ROWS_CHANCE else 1


## Decide se o trecho que está sendo montado ganha um ímã de petiscos.
## Chamar uma vez por trecho com itens.
## Conta um trecho com itens e diz se ele vira desafio de ortografia.
## can_place: só retas recebem os portões.
func roll_challenge(can_place: bool) -> bool:
	_chunks_since_challenge += 1
	if not can_place or _chunks_since_challenge < CHALLENGE_MIN_GAP:
		return false
	if rng.randf() < CHALLENGE_CHANCE:
		_chunks_since_challenge = 0
		return true
	return false


## Conta um trecho e diz se o próximo vira trecho especial.
## distance: metros de pista já montados; same_biome: o trecho todo cabe num cenário só.
func roll_special(previous: int, distance: float, same_biome: bool = true) -> bool:
	_chunks_since_special += 1
	if previous != Segment.STRAIGHT or distance < SPECIAL_FIRST_DISTANCE or not same_biome:
		return false
	if _chunks_since_special < SPECIAL_MIN_GAP:
		return false
	if rng.randf() < SPECIAL_CHANCE:
		_chunks_since_special = 0
		return true
	return false


## A pista está baixa demais para um trecho especial e precisa subir uma rampa antes?
static func special_needs_climb(height: float) -> bool:
	return height < SPECIAL_MIN_HEIGHT


## Fileira de um trecho especial: só caixotes (ou colmeias) para desviar,
## nunca nas três faixas, porque lá não dá para pular nem deslizar.
func make_special_row(difficulty: float) -> Array[int]:
	var row: Array[int] = []
	row.resize(LANES)
	row.fill(Obstacle.NONE)
	var count := 2 if rng.randf() < clampf(difficulty, 0.0, 1.0) * TWO_OBSTACLES_CHANCE else 1
	var lanes: Array[int] = [0, 1, 2]
	_shuffle(lanes)
	for i in count:
		row[lanes[i]] = Obstacle.BLOCK
	return row


func roll_carrot() -> bool:
	_chunks_since_carrot += 1
	if _chunks_since_carrot < CARROT_MIN_GAP:
		return false
	if rng.randf() < CARROT_CHANCE:
		_chunks_since_carrot = 0
		return true
	return false


func roll_apple() -> bool:
	_chunks_since_apple += 1
	if _chunks_since_apple < APPLE_MIN_GAP:
		return false
	if rng.randf() < APPLE_CHANCE:
		_chunks_since_apple = 0
		return true
	return false


func roll_shield() -> bool:
	_chunks_since_shield += 1
	if _chunks_since_shield < SHIELD_MIN_GAP:
		return false
	if rng.randf() < SHIELD_CHANCE:
		_chunks_since_shield = 0
		return true
	return false


func roll_magnet() -> bool:
	_chunks_since_magnet += 1
	if _chunks_since_magnet < MAGNET_MIN_GAP:
		return false
	if rng.randf() < MAGNET_CHANCE:
		_chunks_since_magnet = 0
		return true
	return false


## Sorteia uma fileira: um tipo de Obstacle por faixa.
## Com allow_cart = false (curvas suaves), o carrinho vira bloco.
func make_row(difficulty: float, allow_cart: bool = true) -> Array[int]:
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

	if not allow_cart:
		for lane in LANES:
			if row[lane] == Obstacle.CART:
				row[lane] = Obstacle.BLOCK

	# Com as 3 faixas ocupadas, garante uma saída pulável ou deslizável.
	if not is_passable(row):
		row[lanes[0]] = Obstacle.LOW if rng.randf() < 0.5 else Obstacle.HIGH
	return row


## Onde nasce a caçamba do portal, para uma pista que começa em `start` metros:
## a primeira caçamba depois desta distância (INF se já passou do trecho).
func pick_portal_distance(start: float) -> float:
	if start >= PORTAL_MAX_DISTANCE:
		return INF
	return rng.randf_range(maxf(start, PORTAL_MIN_DISTANCE), PORTAL_MAX_DISTANCE)


## Escolhe a caçamba da fileira que leva o portal e devolve a faixa dela. Se a
## fileira não tem nenhuma, uma faixa vira caçamba, sem fechar a passagem.
func place_portal(row: Array[int]) -> int:
	var found := row.find(Obstacle.BLOCK)
	if found >= 0:
		return found
	var lanes: Array[int] = [0, 1, 2]
	_shuffle(lanes)
	for lane in lanes:
		var changed: Array[int] = row.duplicate()
		changed[lane] = Obstacle.BLOCK
		if is_passable(changed):
			row[lane] = Obstacle.BLOCK
			return lane
	return -1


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
	var total := WEIGHT_BLOCK + WEIGHT_LOW + WEIGHT_HIGH + WEIGHT_PIT + cart_weight
	var roll := rng.randf() * total
	if roll < WEIGHT_BLOCK:
		return Obstacle.BLOCK
	roll -= WEIGHT_BLOCK
	if roll < WEIGHT_LOW:
		return Obstacle.LOW
	roll -= WEIGHT_LOW
	if roll < WEIGHT_HIGH:
		return Obstacle.HIGH
	roll -= WEIGHT_HIGH
	if roll < WEIGHT_PIT:
		return Obstacle.PIT
	return Obstacle.CART


func _shuffle(values: Array[int]) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := values[i]
		values[i] = values[j]
		values[j] = tmp
