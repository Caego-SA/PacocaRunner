class_name Lives
extends RefCounted
## Vidas da corrida: cada batida gasta uma; enquanto sobrar alguma, a Paçoca
## volta RESPAWN_BACK metros antes do ponto da batida em vez de recomeçar do zero.
## Lógica pura, sem nós: testada em tests/run_tests.gd.

const MAX_LIVES := 3 ## vidas no começo de cada corrida
const RESPAWN_BACK := 30.0 ## metros que a Paçoca volta ao perder uma vida

var left: int = MAX_LIVES


## Volta para todas as vidas (corrida nova).
func refill() -> void:
	left = MAX_LIVES


## Gasta uma vida. Devolve true se ainda sobrou alguma (a corrida continua).
func lose() -> bool:
	left = maxi(left - 1, 0)
	return left > 0


## Onde a Paçoca volta a correr depois de perder uma vida na distância dada.
static func respawn_distance(distance: float) -> float:
	return maxf(distance - RESPAWN_BACK, 0.0)
