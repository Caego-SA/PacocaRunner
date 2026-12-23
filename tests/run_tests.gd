extends SceneTree
## Testes de lógica pura, sem dependências externas.
## Rodar: godot --headless -s tests/run_tests.gd

const Generator := preload("res://scripts/pattern_generator.gd")
const Words := preload("res://scripts/word_bank.gd")
const Kit := preload("res://scripts/scenery_kit.gd")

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
	test_word_bank_entries()
	test_challenge_lanes()
	test_challenge_no_recent_repeat()
	test_challenge_spacing()
	test_biome_by_distance()
	test_carrot_spacing()
	test_apple_spacing()
	test_shield_spacing()
	test_special_rows()
	test_special_spacing()
	test_shop_prices()
	test_accessory_meshes()
	test_portal_row()
	test_space_path_shape()
	test_space_path_rows()
	test_times_table()
	test_space_gaps_are_jumpable()
	test_rocks_touch_the_ground()
	test_album_pages()
	test_lives()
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


func test_word_bank_entries() -> void:
	var seen: Array[String] = []
	var answers: Array[String] = []
	for entry in Words.WORDS:
		var pattern: String = entry[0]
		check(entry.size() == 4, "%s deveria ter palavra, resposta e duas erradas" % pattern)
		check(pattern.count(Words.BLANK) == 1, "%s deveria ter uma lacuna" % pattern)
		check(pattern not in seen, "%s repetida no banco" % pattern)
		seen.append(pattern)
		var options: Array[String] = []
		for k in range(1, 4):
			var option: String = entry[k]
			check(option in Words.ALLOWED, "%s: opção %s fora de s, ss, ç, z, j, g, r, rr, x, ch" % [pattern, option])
			check(option not in options, "%s: opção %s repetida" % [pattern, option])
			options.append(option)
		if entry[1] not in answers:
			answers.append(entry[1])
	for spelling in Words.ALLOWED:
		check(spelling in answers, "nenhuma palavra com resposta %s" % spelling)


func test_challenge_lanes() -> void:
	var bank := Words.new()
	bank.rng.seed = 3
	for index in Words.WORDS.size():
		var challenge := bank.make_challenge(index)
		check(challenge.options.size() == 3, "%s deveria ter 3 opções" % challenge.pattern)
		check(challenge.options[challenge.correct_lane] == challenge.answer, "%s: faixa certa errada" % challenge.pattern)
		check(Words.BLANK not in challenge.full_word(), "%s: palavra completa com lacuna" % challenge.pattern)
		check(Words.BLANK_DISPLAY in challenge.display(), "%s: lacuna sumiu na tela" % challenge.pattern)
	check(bank.make_challenge(Words.WORDS.find(["pa_oca", "ç", "ss", "s"])).full_word() == "PAÇOCA", "PAÇOCA em maiúsculas")
	var lanes := [0, 0, 0]
	for i in 300:
		lanes[bank.pick().correct_lane] += 1
	for lane in 3:
		check(lanes[lane] > 50, "resposta certa quase nunca na faixa %d: %s" % [lane, lanes])


func test_challenge_no_recent_repeat() -> void:
	var bank := Words.new()
	bank.rng.seed = 9
	var history: Array[String] = []
	for i in 300:
		var pattern := bank.pick().pattern
		var window := history.slice(maxi(history.size() - Words.RECENT_LIMIT, 0))
		check(pattern not in window, "%s repetiu cedo demais" % pattern)
		history.append(pattern)


func test_challenge_spacing() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		var since_last := 0
		var first := -1
		var count := 0
		for i in 300:
			since_last += 1
			var is_straight := i % 3 != 2
			if gen.roll_challenge(is_straight):
				check(is_straight, "desafio fora da reta")
				if first < 0:
					first = i
				else:
					check(since_last >= Generator.CHALLENGE_MIN_GAP, "desafios com só %d trechos de intervalo" % since_last)
				since_last = 0
				count += 1
		check(first >= Generator.CHALLENGE_FIRST_GAP - 1 and first < 12, "primeiro desafio no trecho %d (semente %d)" % [first, seed_value])
		check(count > 20, "poucos desafios em 300 trechos: %d" % count)


func test_biome_by_distance() -> void:
	check(Generator.biome_at(0.0) == Generator.Biome.TOWN, "largada deveria ser no calçadão")
	check(Generator.biome_at(Generator.FOREST_DISTANCE - 1.0) == Generator.Biome.TOWN, "floresta cedo demais")
	check(Generator.biome_at(Generator.FOREST_DISTANCE) == Generator.Biome.FOREST, "floresta não começou")
	check(Generator.biome_at(Generator.CITY_DISTANCE - 1.0) == Generator.Biome.FOREST, "floresta acabou cedo demais")
	check(Generator.biome_at(Generator.CITY_DISTANCE) == Generator.Biome.CITY, "cidade não começou")
	check(Generator.biome_at(Generator.RAIN_DISTANCE - 1.0) == Generator.Biome.CITY, "cidade acabou cedo demais")
	check(Generator.biome_at(Generator.RAIN_DISTANCE) == Generator.Biome.TOWN_RAIN, "chuva no calçadão não começou")
	check(Generator.biome_at(Generator.RAIN_DISTANCE * 3.0) == Generator.Biome.TOWN_RAIN, "chuva acabou")
	check(Generator.RAIN_DISTANCE > Generator.CITY_DISTANCE, "chuva antes da cidade")
	check(Generator.scenery_of(Generator.Biome.TOWN_RAIN) == Generator.Biome.TOWN, "chuva deveria usar o calçadão")
	check(Generator.scenery_of(Generator.Biome.CITY) == Generator.Biome.CITY, "cidade deveria usar as peças dela")
	check(Generator.is_rainy(Generator.Biome.TOWN_RAIN) and not Generator.is_rainy(Generator.Biome.TOWN), "chuva só no calçadão molhado")
	check(Generator.CITY_DISTANCE > Generator.FOREST_DISTANCE, "cidade antes da floresta")


func test_apple_spacing() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		var since_last := 0
		var apples := 0
		for i in 500:
			since_last += 1
			if gen.roll_apple():
				check(since_last >= Generator.APPLE_MIN_GAP, "maçã com só %d trechos de intervalo" % since_last)
				since_last = 0
				apples += 1
		check(apples > 0, "nenhuma maçã em 500 trechos (semente %d)" % seed_value)


func test_shield_spacing() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		var since_last := 0
		var shields := 0
		for i in 500:
			since_last += 1
			if gen.roll_shield():
				check(since_last >= Generator.SHIELD_MIN_GAP, "escudo com só %d trechos de intervalo" % since_last)
				since_last = 0
				shields += 1
		check(shields > 0, "nenhum escudo em 500 trechos (semente %d)" % seed_value)


func test_carrot_spacing() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		var since_last := 0
		var carrots := 0
		for i in 500:
			since_last += 1
			if gen.roll_carrot():
				check(since_last >= Generator.CARROT_MIN_GAP, "cenoura com só %d trechos de intervalo" % since_last)
				since_last = 0
				carrots += 1
		check(carrots > 0, "nenhuma cenoura em 500 trechos (semente %d)" % seed_value)


func test_special_rows() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		for difficulty in [0.0, 0.5, 1.0]:
			for i in 200:
				var row := gen.make_special_row(difficulty)
				var blocks := row.count(Generator.Obstacle.BLOCK)
				check(blocks >= 1 and blocks <= 2, "trecho especial com %d caixotes: %s" % [blocks, row])
				check(gen.free_lane(row) >= 0, "trecho especial sem faixa livre: %s" % [row])


func test_special_spacing() -> void:
	for seed_value in range(1, 21):
		var gen := Generator.new(seed_value)
		var since := Generator.SPECIAL_MIN_GAP
		var count := 0
		for i in 2000:
			var distance := i * 20.0
			var previous := Generator.Segment.STRAIGHT if i % 3 != 0 else Generator.Segment.CORNER_LEFT
			var special := gen.roll_special(previous, distance)
			since += 1
			if special:
				count += 1
				check(previous == Generator.Segment.STRAIGHT, "trecho especial depois de curva")
				check(distance >= Generator.SPECIAL_FIRST_DISTANCE, "trecho especial cedo demais: %.0f m" % distance)
				check(since >= Generator.SPECIAL_MIN_GAP, "trechos especiais perto demais: %d" % since)
				since = 0
		check(count > 0, "nenhum trecho especial em 2000 trechos (semente %d)" % seed_value)


func test_shop_prices() -> void:
	for id in ShopCatalog.ORDER:
		check(ShopCatalog.ENTRIES.has(id), "item da loja sem cadastro: %s" % id)
		check(ShopCatalog.price(id) > 0 or ShopCatalog.is_secret(id), "preço inicial inválido: %s" % id)
		if ShopCatalog.kind_of(id) == ShopCatalog.Kind.UPGRADE:
			var top := ShopCatalog.max_level(id)
			var last := 0
			for level in top:
				var cost := ShopCatalog.price(id, level)
				check(cost > last, "melhoria %s não fica mais cara no nível %d" % [id, level])
				last = cost
			check(ShopCatalog.price(id, top) == -1, "melhoria %s passa do nível máximo" % id)
		elif ShopCatalog.kind_of(id) == ShopCatalog.Kind.ITEM:
			check(ShopCatalog.price(id, 0, ShopCatalog.MAX_ITEM_STOCK) == -1, "item %s passa do estoque" % id)
		else:
			check(ShopCatalog.price(id, 0, 0, true) == -1, "adereço %s comprado duas vezes" % id)
	check(is_equal_approx(ShopCatalog.magnet_duration(8.0, 2), 12.0), "ímã nível 2 deveria durar 12 s")
	check(is_equal_approx(ShopCatalog.carrot_duration(5.0, 4), 9.0), "cenoura nível 4 deveria durar 9 s")


func test_album_pages() -> void:
	var total := 0
	for rule in WordBank.ALBUM_RULES:
		var words := WordBank.album_words(rule)
		check(not words.is_empty(), "página do álbum vazia: %s" % rule)
		total += words.size()
		for word in words:
			check(WordBank.album_rule_of(word) == rule, "palavra %s fora da página %s" % [word, rule])
			check(word == word.to_upper() and not WordBank.BLANK in word, "palavra do álbum mal formada: %s" % word)
			var gap := WordBank.album_gap(word)
			check(gap >= 0 and word.substr(gap, rule.length()) == rule.to_upper(), "lacuna fora do lugar em %s" % word)
	check(WordBank.album_gap("NADA DISSO") == -1, "lacuna de palavra fora do banco")
	check(total == WordBank.WORDS.size(), "álbum tem %d palavras, banco tem %d" % [total, WordBank.WORDS.size()])


func test_lives() -> void:
	var lives := Lives.new()
	check(lives.left == Lives.MAX_LIVES, "corrida deveria começar com todas as vidas")
	for i in Lives.MAX_LIVES - 1:
		check(lives.lose(), "ainda deveria sobrar vida depois da batida %d" % (i + 1))
	check(not lives.lose(), "a última batida deveria acabar a corrida")
	check(lives.left == 0, "vidas não podem ficar negativas")
	check(not lives.lose() and lives.left == 0, "bater sem vidas não pode dar vida negativa")
	lives.refill()
	check(lives.left == Lives.MAX_LIVES, "corrida nova deveria encher as vidas")
	check(is_equal_approx(Lives.respawn_distance(500.0), 500.0 - Lives.RESPAWN_BACK), "volta errada depois de perder vida")
	check(Lives.respawn_distance(Lives.RESPAWN_BACK * 0.5) == 0.0, "volta não pode passar da largada")


## Todo adereço da loja tem uma malha própria, leve e no lugar da cabeça.
func test_accessory_meshes() -> void:
	const MAX_TRIANGLES := 8000
	var head := AABB(Vector3(-0.45, 0.75, -0.9), Vector3(0.9, 1.0, 0.8))
	for id in ShopCatalog.ORDER:
		if ShopCatalog.kind_of(id) != ShopCatalog.Kind.ACCESSORY:
			continue
		var mesh := Headwear.mesh(id)
		check(mesh != null and mesh.get_surface_count() == 1, "adereço sem malha: %s" % id)
		if mesh == null:
			continue
		var triangles := mesh.get_faces().size() / 3
		check(triangles <= MAX_TRIANGLES, "adereço %s pesado: %d triângulos" % [id, triangles])
		check(head.encloses(mesh.get_aabb()), "adereço %s fora da cabeça: %s" % [id, mesh.get_aabb()])
	check(Headwear.mesh(ShopCatalog.SHIELD_ITEM) == null, "item que não é adereço não deveria ter malha")


## A caçamba do portal sempre existe na fileira e nunca fecha a passagem.
func test_portal_row() -> void:
	for seed_value in range(1, 41):
		var gen := Generator.new(seed_value)
		for i in 50:
			var row := gen.make_row(1.0)
			var lane := gen.place_portal(row)
			check(lane >= 0 and row[lane] == Generator.Obstacle.BLOCK, "portal sem caçamba em %s" % [row])
			check(Generator.is_passable(row), "portal fechou a passagem em %s" % [row])
		var spot := gen.pick_portal_distance(0.0)
		check(Generator.biome_at(spot) == Generator.Biome.CITY, "portal fora do centro (%.0f m)" % spot)
		check(gen.pick_portal_distance(Generator.RAIN_DISTANCE) == INF, "portal depois do centro")


## Curvas suaves para os dois lados e inclinadas para dentro, subida, descida,
## duas voltas completas, e nenhuma quina entre os trechos.
func test_space_path_shape() -> void:
	const STEP := 0.5
	const MAX_TURN := deg_to_rad(4.0) ## giro por passo: a torção é o mais rápido
	for seed_value in range(1, 31):
		var path := SpacePath.new(seed_value)
		var total := 0.0
		for section in path.sections:
			total += SpacePath.section_length(section)
		check(is_equal_approx(total, SpacePath.LENGTH), "a fase secreta tem %.0f m" % total)
		for section: int in SpacePath.MIDDLE:
			check(path.sections.count(section) == SpacePath.MIDDLE.count(section), "falta um trecho %d" % section)
		var twist := 0.0
		var s := -10.0
		while s < SpacePath.LENGTH + 10.0:
			var a := path.frame(s)
			var b := path.frame(s + STEP)
			check(absf(a.origin.distance_to(b.origin) - STEP) < 0.01, "a pista pula em %.1f m" % s)
			check(a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()) < MAX_TURN, "quina na pista em %.1f m" % s)
			var turn := wrapf(path.angles(s + STEP).y - path.angles(s).y, -PI, PI)
			if absf(turn) > 0.001:
				check(path.angles(s + STEP / 2.0).z * turn > 0.0, "curva inclinada para fora em %.1f m" % s)
			if SpacePath.is_twist(path.section_at(s)) and SpacePath.is_twist(path.section_at(s + STEP)):
				twist += absf(path.angles(s + STEP).z - path.angles(s).z)
			s += STEP
		check(absf(twist - 2.0 * TAU) < 0.05, "a pista torceu %.2f voltas" % (twist / TAU))


## Todo tipo de desafio aparece, com faixa livre e espaço para reagir.
func test_space_path_rows() -> void:
	for seed_value in range(1, 61):
		var path := SpacePath.new(seed_value)
		var kinds := {}
		var end := 0.0
		for row in path.rows:
			kinds[row.kind] = true
			check(row.s - end >= SpacePath.ROW_SPACING_END, "desafios grudados em %.0f m" % row.s)
			end = row.s + row.length
			var by_lane: bool = row.kind == SpacePath.RowKind.METEOR or row.kind == SpacePath.RowKind.GAP_LANES
			check(not by_lane or (row.lanes.has(false) and row.lanes.has(true)), "desafio sem faixa livre em %.0f m" % row.s)
			if row.is_gap():
				var middle := row.s + row.length / 2.0
				for lane in Generator.LANES:
					check(path.is_missing(middle, Generator.lane_x(lane)) == row.lanes[lane], "vão na faixa errada em %.0f m" % row.s)
				check(not SpacePath.is_twist(path.section_at(row.s)), "vão onde a pista torce")
		check(end <= SpacePath.LENGTH - 30.0, "desafio em cima do portal de saída")
		var gates := path.rows.filter(func(row: SpacePath.Row) -> bool: return row.kind == SpacePath.RowKind.GATES)
		check(gates.size() == SpacePath.GATE_DISTANCES.size(), "fase com %d desafios de tabuada" % gates.size())
		for row: SpacePath.Row in gates:
			check(not SpacePath.is_twist(path.section_at(row.s)), "portões onde a pista torce")
		check(kinds.size() == SpacePath.RowKind.size(), "fase com só %d tipos de desafio" % kinds.size())


## Toda conta tem uma resposta certa e duas erradas, e a fase não repete conta.
func test_times_table() -> void:
	var table := TimesTable.new()
	for left in range(TimesTable.MIN_FACTOR, TimesTable.MAX_FACTOR + 1):
		for right in range(TimesTable.MIN_FACTOR, TimesTable.MAX_FACTOR + 1):
			for i in 5:
				var question := table.make_question(left, right)
				var name := question.full_word()
				check(question.options.size() == 3 and question.options.count(str(left * right)) == 1, "opções erradas em %s" % name)
				check(question.options[question.correct_lane] == str(left * right), "portão certo trocado em %s" % name)
				check(question.options[0] != question.options[1] and question.options[1] != question.options[2] and question.options[0] != question.options[2], "opção repetida em %s" % name)
				check(question.display().ends_with("?") and question.spoken().ends_with("?"), "a pergunta mostra a resposta: %s" % name)
	for i in 200:
		var phase := TimesTable.new()
		var seen := {}
		for level in SpacePath.GATE_DISTANCES.size():
			seen[phase.pick(level).answer] = true
		check(seen.size() == SpacePath.GATE_DISTANCES.size(), "conta repetida na mesma fase")


## O pulo atravessa o vão inteiro mesmo na velocidade mais baixa, com folga.
func test_space_gaps_are_jumpable() -> void:
	const START_SPEED := 10.0 ## GameState.START_SPEED
	const JUMP_TIME := 2.0 * 7.0 / 25.0 ## Player: 2 * JUMP_VELOCITY / GRAVITY
	check(START_SPEED * JUMP_TIME > SpacePath.GAP_LENGTH + 0.8, "vão grande demais para o pulo")


## Cada pedra (parte solta da malha) precisa ter a base no chão, sem flutuar.
func test_rocks_touch_the_ground() -> void:
	for rock: StringName in [&"RockSmall", &"Boulder"]:
		var bottoms := _part_bottoms(Kit.mesh(rock))
		check(bottoms.size() > 1, "%s deveria ter mais de uma pedra" % rock)
		for bottom in bottoms:
			check(bottom <= 0.01, "%s com uma pedra a %.2f m do chão" % [rock, bottom])


## Altura mais baixa de cada parte solta da malha (vértices ligados por triângulos).
func _part_bottoms(mesh: Mesh) -> Array[float]:
	var faces := mesh.get_faces()
	var parent: Dictionary = {}
	for i in range(0, faces.size(), 3):
		for j in 3:
			var point := faces[i + j].snappedf(0.0001)
			if not parent.has(point):
				parent[point] = point
			parent[_part_root(parent, point)] = _part_root(parent, faces[i].snappedf(0.0001))
	var bottoms: Dictionary = {}
	for point: Vector3 in parent:
		var part := _part_root(parent, point)
		bottoms[part] = minf(bottoms.get(part, INF), point.y)
	var result: Array[float] = []
	result.assign(bottoms.values())
	return result


func _part_root(parent: Dictionary, point: Vector3) -> Vector3:
	while parent[point] != point:
		point = parent[point]
	return point
