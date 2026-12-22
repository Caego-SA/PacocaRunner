class_name TimesTable
extends RefCounted
## Desafios de tabuada da fase secreta: uma conta de multiplicar e três
## respostas, uma por portão. As erradas são as confusões mais comuns
## (a conta vizinha na tabuada, ou dez a mais ou a menos).
## Lógica pura, sem nós: testada em tests/run_tests.gd.

## Tabuadas de cada desafio da fase, da mais fácil à mais difícil.
const LEVELS: Array[Vector2i] = [Vector2i(2, 5), Vector2i(3, 7), Vector2i(6, 9)]
const MIN_FACTOR := 2
const MAX_FACTOR := 9


## Uma conta sorteada. Funciona como o desafio de ortografia: os portões, o Hud
## e o GameState tratam os dois do mesmo jeito.
class Question:
	extends WordBank.Challenge
	var left := 2
	var right := 2

	func display() -> String:
		return "%d × %d = ?" % [left, right]

	func full_word() -> String:
		return "%d × %d = %s" % [left, right, answer]

	## Só a pergunta: a dica falada não pode dar a resposta.
	func spoken() -> String:
		return "Quanto é %d vezes %d?" % [left, right]

	func is_word() -> bool:
		return false


var rng: RandomNumberGenerator
var _asked: Array[int] = [] ## respostas já pedidas (7 × 8 e 8 × 7 contam como a mesma)


func _init(shared_rng: RandomNumberGenerator = null) -> void:
	rng = shared_rng if shared_rng else RandomNumberGenerator.new()


## Sorteia a conta do desafio número `level` (0 = primeiro), sem repetir resposta.
func pick(level: int) -> Question:
	var tables := LEVELS[clampi(level, 0, LEVELS.size() - 1)]
	var pairs: Array[Vector2i] = []
	for left in range(tables.x, tables.y + 1):
		for right in range(MIN_FACTOR, MAX_FACTOR + 1):
			if left * right not in _asked:
				pairs.append(Vector2i(left, right))
	var pair := pairs[rng.randi_range(0, pairs.size() - 1)]
	_asked.append(pair.x * pair.y)
	return make_question(pair.x, pair.y)


func make_question(left: int, right: int) -> Question:
	var question := Question.new()
	question.left = left
	question.right = right
	question.answer = str(left * right)
	var wrong := wrong_answers(left, right)
	_shuffle(wrong)
	var options: Array[int] = [left * right, wrong[0], wrong[1]]
	_shuffle(options)
	for option in options:
		question.options.append(str(option))
	question.correct_lane = options.find(left * right)
	return question


## Respostas erradas possíveis, todas diferentes entre si e da certa.
static func wrong_answers(left: int, right: int) -> Array[int]:
	var result: Array[int] = []
	var right_answer := left * right
	for value: int in [right_answer + left, right_answer - left, right_answer + right, right_answer - right, right_answer + 10, right_answer - 10]:
		if value > 1 and value < 100 and value != right_answer and value not in result:
			result.append(value)
	return result


func _shuffle(values: Array[int]) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := values[i]
		values[i] = values[j]
		values[j] = swap
