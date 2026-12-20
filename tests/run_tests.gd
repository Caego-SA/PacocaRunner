extends SceneTree
## Testes de lógica pura, sem dependências externas.
## Rodar: godot --headless -s tests/run_tests.gd

const Generator := preload("res://scripts/pattern_generator.gd")

var _failures := 0
var _checks := 0


func _init() -> void:
	test_rows_always_passable()
	test_easy_rows_have_one_obstacle()
	test_no_cart_at_zero_difficulty()
	test_easy_chunks_have_one_row()
	test_seed_is_deterministic()
	test_free_lane_is_empty()
	test_lane_positions()
	print("%d verificações, %d falhas" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FALHOU: ", message)


func test_rows_always_passable() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		for difficulty in [0.0, 0.25, 0.5, 0.75, 1.0]:
			for i in 200:
				var row := gen.make_row(difficulty)
				check(Generator.is_passable(row), "fileira sem saída %s (dif. %.2f)" % [row, difficulty])


func test_easy_rows_have_one_obstacle() -> void:
	var gen := Generator.new(7)
	for i in 500:
		var row := gen.make_row(0.0)
		check(row.count(Generator.Obstacle.NONE) == 2, "dificuldade 0 deveria ter 1 obstáculo: %s" % [row])


func test_no_cart_at_zero_difficulty() -> void:
	var gen := Generator.new(11)
	for i in 500:
		check(not gen.make_row(0.0).has(Generator.Obstacle.CART), "carrinho com dificuldade 0")


func test_easy_chunks_have_one_row() -> void:
	var gen := Generator.new(3)
	for i in 200:
		check(gen.rows_for_chunk(0.0) == 1, "dificuldade 0 deveria ter 1 fileira por trecho")


func test_seed_is_deterministic() -> void:
	var a := Generator.new(42)
	var b := Generator.new(42)
	for i in 100:
		check(a.make_row(0.6) == b.make_row(0.6), "mesma semente gerou fileiras diferentes")


func test_free_lane_is_empty() -> void:
	var gen := Generator.new(5)
	for i in 300:
		var row := gen.make_row(1.0)
		var lane := gen.free_lane(row)
		if lane >= 0:
			check(row[lane] == Generator.Obstacle.NONE, "free_lane devolveu faixa ocupada")
		else:
			check(not row.has(Generator.Obstacle.NONE), "free_lane devolveu -1 com faixa vazia")


func test_lane_positions() -> void:
	check(is_equal_approx(Generator.lane_x(0), -Generator.LANE_WIDTH), "faixa 0 fora do lugar")
	check(is_equal_approx(Generator.lane_x(1), 0.0), "faixa 1 fora do lugar")
	check(is_equal_approx(Generator.lane_x(2), Generator.LANE_WIDTH), "faixa 2 fora do lugar")
