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
	test_straight_after_corner()
	test_track_never_turns_back()
	test_height_stays_in_bounds()
	test_gap_only_after_straight()
	test_no_cart_when_disallowed()
	test_magnet_spacing()
	test_pits_appear_and_are_jumpable()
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


## Simula uma pista longa e devolve a lista de segmentos sorteados.
func _simulate_track(seed_value: int, steps: int, difficulty: float) -> Array[int]:
	var gen := Generator.new(seed_value)
	var kinds: Array[int] = []
	var previous: int = Generator.Segment.STRAIGHT
	var net_turn := 0
	var height := 0.0
	for i in steps:
		var kind := gen.next_segment_kind(previous, net_turn, height, difficulty)
		net_turn += Generator.segment_turn_steps(kind)
		height += Generator.segment_rise(kind)
		kinds.append(kind)
		previous = kind
	return kinds


func test_straight_after_corner() -> void:
	var kinds := _simulate_track(9, 3000, 0.7)
	for i in range(1, kinds.size()):
		if Generator.is_corner(kinds[i - 1]):
			check(kinds[i] == Generator.Segment.STRAIGHT, "depois de curva veio %d" % kinds[i])


func test_track_never_turns_back() -> void:
	for seed_value in range(1, 11):
		var net_turn := 0
		var corners := 0
		var curves := 0
		for kind in _simulate_track(seed_value, 2000, 1.0):
			net_turn += Generator.segment_turn_steps(kind)
			if Generator.is_corner(kind):
				corners += 1
			if Generator.is_curve(kind):
				curves += 1
			check(absi(net_turn) <= Generator.MAX_NET_TURN, "soma de curvas %d" % net_turn)
		check(corners > 100, "poucas curvas fechadas sorteadas (%d)" % corners)
		check(curves > 100, "poucas curvas suaves sorteadas (%d)" % curves)


func test_height_stays_in_bounds() -> void:
	for seed_value in range(1, 11):
		var height := 0.0
		for kind in _simulate_track(seed_value, 2000, 0.5):
			height += Generator.segment_rise(kind)
			check(height >= Generator.MIN_HEIGHT and height <= Generator.MAX_HEIGHT, "altura %.1f" % height)


func test_gap_only_after_straight() -> void:
	var kinds := _simulate_track(13, 3000, 1.0)
	var gaps := 0
	for i in range(1, kinds.size()):
		if kinds[i] == Generator.Segment.GAP:
			gaps += 1
			check(kinds[i - 1] == Generator.Segment.STRAIGHT, "buraco depois de %d" % kinds[i - 1])
	check(gaps > 50, "poucos buracos sorteados (%d)" % gaps)


func test_no_cart_when_disallowed() -> void:
	var gen := Generator.new(21)
	for i in 1000:
		var row := gen.make_row(1.0, false)
		check(not row.has(Generator.Obstacle.CART), "carrinho numa curva suave")
		check(Generator.is_passable(row), "fileira sem saída na curva %s" % [row])


func test_magnet_spacing() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		var since_last := 0
		var magnets := 0
		for i in 400:
			since_last += 1
			if gen.roll_magnet():
				check(since_last >= Generator.MAGNET_MIN_GAP, "ímã com só %d trechos de intervalo" % since_last)
				since_last = 0
				magnets += 1
		check(magnets > 0, "nenhum ímã em 400 trechos (semente %d)" % seed_value)


func test_pits_appear_and_are_jumpable() -> void:
	check(Generator.is_jumpable(Generator.Obstacle.PIT), "buraco deveria ser pulável")
	check(Generator.is_passable([Generator.Obstacle.PIT, Generator.Obstacle.BLOCK, Generator.Obstacle.BLOCK] as Array[int]),
		"fileira com buraco deveria ter saída")
	var gen := Generator.new(5)
	var pits := 0
	for i in 500:
		pits += gen.make_row(0.5).count(Generator.Obstacle.PIT)
	check(pits > 0, "nenhum buraco em 500 fileiras")
