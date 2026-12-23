extends SceneTree
## Testes com a cena do jogo rodando de verdade (pista, Paçoca, HUD e sinais).
## Rodar: godot --headless --fixed-fps 60 -s tests/run_scene_tests.gd
## Usa um arquivo de progresso próprio: não mexe no save de quem está jogando.

const GAME_SCENE := "res://scenes/Game.tscn"
const TEST_SAVE := "user://test_save.cfg"
const FAST_SPEED := 24.0 ## m/s, perto do teto: é onde os erros da pista aparecem
const LONG_RUN := 3000.0 ## metros: passa pelos quatro cenários
const MIN_ROW_GAP := 7.0 ## metros entre duas fileiras do mesmo trecho
const RESPAWNS := 25

var _failures := 0
var _checks := 0
var _state: Node
var _save: Node
var _audio: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_state = root.get_node("GameState")
	_save = root.get_node("SaveManager")
	_audio = root.get_node("AudioManager")
	_save.save_path = TEST_SAVE
	_save.reset_progress()
	await test_long_run()
	await test_challenge_after_respawn()
	await test_crash_in_the_air_lands()
	await test_pit_shows_the_head()
	await test_rain_stops_on_restart()
	await test_coins_after_the_end()
	await test_lost_touch()
	await test_stumble_leaves_the_obstacle()
	await test_boost_ends_over_the_canal()
	await test_surfboard_crosses_the_canal()
	await test_fall_sits_on_the_water()
	await test_special_above_the_water()
	await test_pause_when_leaving_the_game()
	await test_android_back_button()
	await test_portal_dumpster_exists()
	await test_space_and_back()
	await test_space_failure_costs_no_life()
	await test_space_fall()
	await test_space_can_be_finished()
	await test_times_table_gates()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	paused = false
	print("%d verificações da cena, %d falhas" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FALHOU: ", message)


## Abre a cena do jogo no menu e começa uma corrida.
func _start_game() -> void:
	paused = false
	_state.track_start = 0.0
	change_scene_to_file(GAME_SCENE)
	await _frames(3)
	_state.start_run()
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _player() -> Node:
	return current_scene.get_node("Player")


func _segments() -> Array:
	return current_scene.get_node("TrackManager")._segments


## Corrida longa com a cenoura sempre ligada, conferindo a pista no caminho.
func test_long_run() -> void:
	await _start_game()
	_state.space_visited = true # sem a fase secreta, que tem os testes dela
	var shown: Array = []
	var on_shown := func(challenge: RefCounted) -> void:
		check(_state.challenge == challenge, "palavra na tela diferente da atual")
		shown.append(challenge)
	var answered: Array = []
	var on_answered := func(challenge: RefCounted, _correct: bool) -> void:
		check(not shown.is_empty() and shown[-1] == challenge, "outra palavra apareceu antes do portão de %s" % challenge.full_word())
		answered.append(challenge)
	_state.challenge_shown.connect(on_shown)
	_state.challenge_answered.connect(on_answered)
	var seen := {}
	var biomes := {}
	var carts := 0
	var two_rows := 0
	var bad_carts := {}
	while _state.distance < LONG_RUN and _state.state == _state.State.RUNNING:
		_state.speed = FAST_SPEED
		_state.activate_boost()
		biomes[_state.biome] = true
		for segment in _segments():
			if not seen.has(segment.get_instance_id()):
				seen[segment.get_instance_id()] = true
				two_rows += _check_rows(segment)
			for item in segment._items.get_children():
				if item.is_in_group("obstacles") and item.kind == PatternGenerator.Obstacle.CART and not item._smashed:
					carts += 1
					if item.position.z > 0.0:
						bad_carts[item.get_instance_id()] = true
		await physics_frame
	_state.challenge_shown.disconnect(on_shown)
	_state.challenge_answered.disconnect(on_answered)
	check(_state.distance >= LONG_RUN, "a corrida com a cenoura parou em %.0f m (%s)" % [_state.distance, _state.last_end_reason])
	check(biomes.size() == 4, "a corrida longa passou por %d cenários" % biomes.size())
	check(carts > 0, "nenhum carrinho na corrida longa")
	check(bad_carts.is_empty(), "%d carrinhos saíram do trecho deles" % bad_carts.size())
	check(two_rows > 0, "nenhum trecho com duas fileiras")
	check(answered.size() > 0, "nenhum desafio na corrida longa")


## Fileiras longe o bastante uma da outra e biscoitos fora dos obstáculos.
## Devolve 1 se o trecho tem duas fileiras.
func _check_rows(segment: Node) -> int:
	if segment.is_special() or segment.is_curve():
		return 0
	var rows: Array[float] = []
	var obstacles: Array = []
	for item in segment._items.get_children():
		if item.is_in_group("obstacles"):
			obstacles.append(item)
			var s: float = -item.position.z
			if not rows.any(func(other: float) -> bool: return absf(other - s) < 0.5):
				rows.append(s)
	for item in segment._items.get_children():
		if item.is_in_group("coins"):
			for obstacle in obstacles:
				check(item.position.distance_to(obstacle.position) > 0.8, "biscoito dentro de um obstáculo")
	if rows.size() == 2:
		check(absf(rows[0] - rows[1]) >= MIN_ROW_GAP, "fileiras a só %.1f m uma da outra" % absf(rows[0] - rows[1]))
		return 1
	return 0


## Depois de perder uma vida em alta velocidade, a palavra aparece antes dos portões.
func test_challenge_after_respawn() -> void:
	var shown: Array = []
	var on_shown := func(challenge: RefCounted) -> void: shown.append(challenge)
	var missing := [0]
	var on_answered := func(challenge: RefCounted, _correct: bool) -> void:
		if challenge not in shown:
			missing[0] += 1
	_state.challenge_shown.connect(on_shown)
	_state.challenge_answered.connect(on_answered)
	await _start_game()
	_state.space_visited = true # sem a fase secreta no caminho
	for i in RESPAWNS:
		_state.lives.refill()
		_state.speed = 28.0
		_state.end_run("crash")
		await _frames(int(_state.RESPAWN_DELAY * 60.0) + 10)
		check(_state.state == _state.State.RUNNING, "a corrida não voltou depois de perder uma vida")
		for frame in 200:
			_state.activate_boost()
			await physics_frame
	_state.challenge_shown.disconnect(on_shown)
	_state.challenge_answered.disconnect(on_answered)
	check(missing[0] == 0, "%d portões sem mostrar a palavra depois de perder uma vida" % missing[0])


## Bateu no meio do pulo: cai sentada no chão, sem ficar flutuando, um pouco para
## trás do obstáculo e ainda de costas para a câmera.
func test_crash_in_the_air_lands() -> void:
	await _start_game()
	await _frames(60)
	var player := _player()
	player._jump()
	await _frames(14)
	check(player.mode == player.Mode.AIR and player._world_y > 0.5, "a Paçoca não estava no ar")
	var before: Vector3 = player._visual.global_position
	player._die("crash")
	check(player._visual.global_position.distance_to(before) < 0.01, "a Paçoca deu um salto na hora da batida")
	await _frames(int(player.KNOCK_TIME * 60.0) + 5)
	var after: Vector3 = player._visual.global_position
	var ground: float = player.segment.ground_world_y(player.distance_on_segment, player.lateral)
	check(absf(after.y - ground) < 0.02, "a Paçoca ficou a %.2f m do chão depois de bater" % (after.y - ground))
	check(player._visual.position.z > player.KNOCK_BACK * 0.9, "a Paçoca não foi para trás ao bater")
	check((player._visual.basis * Vector3.FORWARD).z < -0.99, "a Paçoca não ficou de costas para a câmera")
	await _frames(30)
	check(player._animation.current_animation == player.ANIM_DAZED, "a Paçoca não ficou tonta depois de bater")


## Caiu num buraco: some e depois aparece com a cabeça para fora, no meio dele.
func test_pit_shows_the_head() -> void:
	await _start_game()
	await _frames(60)
	var player := _player()
	var pit: Vector3 = player.to_global(Vector3(0.0, 0.0, -1.0))
	player._fall_into_pit(pit)
	await _frames(int((player.PIT_FALL_TIME + player.PIT_PEEK_TIME) * 60.0) + 5)
	var expected: Vector3 = pit + Vector3.UP * player.PIT_PEEK_DEPTH
	check(player._visual.global_position.distance_to(expected) < 0.05, "a Paçoca não apareceu no meio do buraco")


## Morreu na chuva e recomeçou: o calçadão com sol não pode ter barulho de chuva.
func test_rain_stops_on_restart() -> void:
	await _start_game()
	_audio._silent = false
	_state.enter_biome(PatternGenerator.Biome.TOWN_RAIN)
	check(_audio._raining, "a chuva não começou")
	_state.lives.left = 1
	_state.end_run("crash")
	_state.restart()
	await _frames(5)
	check(_state.biome == PatternGenerator.Biome.TOWN, "corrida nova fora do calçadão")
	check(not _audio._raining, "barulho de chuva continua na corrida nova")
	_audio._rain.stop()
	_audio._music.stop()
	_audio._silent = true


## Biscoitos que ainda voavam para a Paçoca no fim da corrida não contam: o
## total da tela já foi para o banco.
func test_coins_after_the_end() -> void:
	await _start_game()
	_state.add_coin()
	_state.lives.left = 1
	_state.end_run("crash")
	var final_score: int = _state.score
	_state.add_coin()
	check(_state.coins == 1 and _state.score == final_score, "biscoito contou depois do fim da corrida")


## O dedo saiu da tela durante a pausa: o próximo gesto tem de valer.
func test_lost_touch() -> void:
	await _start_game()
	var swipe := current_scene.get_node("SwipeInput")
	swipe._unhandled_input(_touch(Vector2(300, 600), true))
	_state.toggle_pause()
	_state.toggle_pause() # a tela não avisou que o dedo saiu
	swipe._unhandled_input(_touch(Vector2(100, 600), true))
	check(swipe._start == Vector2(100, 600), "gesto depois da pausa partiu do toque antigo")


func _touch(position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var touch := InputEventScreenTouch.new()
	touch.position = position
	touch.pressed = pressed
	return touch


## Raspou no obstáculo da faixa que estava deixando: segue para a faixa nova,
## em vez de voltar para dentro do obstáculo.
func test_stumble_leaves_the_obstacle() -> void:
	await _start_game()
	var player := _player()
	var obstacle: Node = load("res://scenes/Obstacle.tscn").instantiate()
	_segments()[0]._items.add_child(obstacle)
	obstacle.position = Vector3(0.0, 0.0, 30.0)
	obstacle.setup(PatternGenerator.Obstacle.BLOCK, 0)
	player._previous_lane = 0
	player.lane = 1
	player.lateral = PatternGenerator.lane_x(0) + 0.8
	player._on_area_entered(obstacle)
	check(player.lane == 1, "raspão devolveu a Paçoca para dentro do obstáculo")
	player._previous_lane = 1
	player.lane = 0
	player.lateral = PatternGenerator.lane_x(0) + 0.8
	player._on_area_entered(obstacle)
	check(player.lane == 1, "raspão deixou a Paçoca entrar no obstáculo")


## A cenoura acabou no meio do canal: a Paçoca termina de atravessar.
func test_boost_ends_over_the_canal() -> void:
	await _start_game()
	var player := _player()
	var gap: Node = load("res://scenes/TrackSegment.tscn").instantiate()
	current_scene.add_child(gap)
	gap.setup(PatternGenerator.Segment.GAP, 0.0, PatternGenerator.new(1), 0.0, true)
	gap.next = _segments()[0]
	gap.position = Vector3(500.0, 0.0, 0.0)
	player.segment = gap
	player._world_y = 0.0
	player.distance_on_segment = gap.GAP_START - 0.2
	_state.activate_boost()
	await _frames(2)
	check(is_nan(gap.ground_world_y(player.distance_on_segment)), "a Paçoca deveria estar em cima do canal")
	_state.boost_time_left = 0.001
	await _frames(30)
	check(_state.state == _state.State.RUNNING, "caiu no canal porque a cenoura acabou no meio dele")


## Trecho alagado: a prancha aparece na rampa, solta espuma só na água, e no fim
## a Paçoca volta a correr sem ficar torta. Vale também num trecho baixo, em que
## a água do rio do fundo cobre a do canal.
func test_surfboard_crosses_the_canal() -> void:
	for height: float in [0.0, -3.0]:
		await _start_game()
		var player := _player()
		var canal: Node = load("res://scenes/TrackSegment.tscn").instantiate()
		current_scene.add_child(canal)
		canal.setup(PatternGenerator.Segment.SPECIAL, 0.0, PatternGenerator.new(1), 0.0, true)
		canal.next = _segments()[0]
		canal.position = Vector3(500.0, height, 0.0)
		player.segment = canal
		player.distance_on_segment = 0.0
		var foam_frames := 0
		for i in 1200:
			if player.segment != canal:
				break
			await physics_frame
			var wake: Node3D = player._board._wake
			if wake.visible:
				foam_frames += 1
				var water: float = maxf(height + canal.CANAL_WATER_TOP, player.BACKDROP.RIVER_LEVEL)
				if wake.global_position.y <= water or absf(wake.global_position.x - player.global_position.x) > 0.01:
					check(false, "a espuma saiu de baixo da prancha ou da água")
					break
		check(player.segment != canal, "a Paçoca não terminou o canal")
		check(foam_frames > 60, "a prancha quase não soltou espuma (%d quadros)" % foam_frames)
		check(not player._board.visible and not player._board._wake.visible, "a prancha continuou depois do canal")
		check(player._visual.position.is_zero_approx() and is_zero_approx(player._visual.rotation.x), "a Paçoca saiu torta da prancha")


## Não pulou o canal: cai na água e fica sentada em cima dela, entre as paredes.
func test_fall_sits_on_the_water() -> void:
	await _start_game()
	var player := _player()
	var gap: Node = load("res://scenes/TrackSegment.tscn").instantiate()
	current_scene.add_child(gap)
	gap.setup(PatternGenerator.Segment.GAP, 0.0, PatternGenerator.new(1), 0.0, true)
	gap.next = _segments()[0]
	gap.position = Vector3(500.0, 0.0, 0.0)
	player.segment = gap
	player._world_y = 0.0
	player.distance_on_segment = gap.GAP_START - 0.2
	await _frames(int(player.KNOCK_TIME * 60.0) + 35)
	check(_state.state == _state.State.RESPAWNING, "a Paçoca não caiu no canal")
	var body: Vector3 = gap.to_local(player._visual.global_position)
	check(absf(body.y - (player.WATER_TOP - player.WATER_SINK)) < 0.02, "a Paçoca ficou a %.2f m da rua, fora da água" % body.y)
	check(-body.z > gap.GAP_START and -body.z < gap.GAP_START + gap.GAP_LENGTH, "a Paçoca ficou dentro da parede do canal")


## Trecho especial sorteado com a pista no ponto mais baixo: a tirolesa e o canal
## não podem ficar debaixo da água do fundo do cenário.
func test_special_above_the_water() -> void:
	var river: float = load("res://scripts/backdrop.gd").RIVER_LEVEL
	for start: float in [PatternGenerator.SPECIAL_FIRST_DISTANCE, PatternGenerator.FOREST_DISTANCE, PatternGenerator.CITY_DISTANCE]:
		await _start_game()
		var track := current_scene.get_node("TrackManager")
		track._track_length = start
		track._last_biome = PatternGenerator.biome_at(start)
		var special: Node = null
		for i in 200:
			# recomeça de uma reta no ponto mais baixo, já na hora de um trecho especial
			track._append(PatternGenerator.Segment.STRAIGHT, true)
			track._track_length = start
			track._segments[-1].position.y = PatternGenerator.MIN_HEIGHT
			track._height = PatternGenerator.MIN_HEIGHT
			track._generator._chunks_since_special = PatternGenerator.SPECIAL_MIN_GAP
			track._current = track._segments[-1]
			track._fill_ahead()
			var first: int = track._segments.find(track._current)
			for segment in track._segments.slice(first):
				if segment.is_special():
					special = segment
					break
			if special:
				break
		check(special != null, "nenhum trecho especial a partir de %.0f m" % start)
		if special == null:
			continue
		var lowest := INF
		for s in range(0, int(special.length) + 1):
			lowest = minf(lowest, special.path_point(s, 0.0).y)
		check(lowest > river, "%s com a pista em %.1f m, abaixo da água (%.1f m)" % [special.ride(), lowest, river])


## Saiu do jogo (ligação, outra aba, outra janela): a corrida pausa sozinha.
func test_pause_when_leaving_the_game() -> void:
	await _start_game()
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(_state.state == _state.State.PAUSED, "a corrida continuou sem o jogador")
	if _state.state == _state.State.PAUSED:
		_state.toggle_pause()


## Corridas que começam no centro: aparece uma caçamba com o portal, só uma.
func test_portal_dumpster_exists() -> void:
	for i in 6:
		await _start_game_at(PatternGenerator.PORTAL_MAX_DISTANCE - 200.0)
		var portals := {}
		while _state.distance < PatternGenerator.RAIN_DISTANCE and _state.state == _state.State.RUNNING:
			_state.speed = FAST_SPEED
			_state.activate_boost()
			_player().set_physics_process(true)
			for segment in _segments():
				for item in segment._items.get_children():
					if item.is_in_group("obstacles") and item.is_portal:
						portals[item.get_instance_id()] = true
						item.is_portal = false # conta e passa reto
			await physics_frame
		check(portals.size() == 1, "%d caçambas com portal no centro" % portals.size())


## Corrida nova com a pista já começando no centro da cidade.
func _start_game_at(distance: float) -> void:
	await _start_game()
	_state.distance = distance
	_state.track_start = distance
	_state.biome = PatternGenerator.biome_at(distance)
	_state._resume = true
	reload_current_scene()
	await _frames(4)
	check(_state.state == _state.State.RUNNING, "a corrida não começou no centro")


## Acerta uma caçamba de portal na faixa da Paçoca, de verdade, pela física.
func _hit_portal() -> void:
	var player := _player()
	for segment in _segments():
		segment.clear_obstacles(player.global_position, 60.0)
	var obstacle: Node = load("res://scenes/Obstacle.tscn").instantiate()
	player.segment._items.add_child(obstacle)
	obstacle.position = Vector3(player.lateral, 0.0, -player.distance_on_segment - 3.0)
	obstacle.setup(PatternGenerator.Obstacle.BLOCK, player.lane, PatternGenerator.Biome.CITY)
	obstacle.add_portal()
	for i in 60:
		if _state.in_space:
			break
		await physics_frame
	check(_state.in_space, "a caçamba do portal não levou para o espaço")
	await _frames(2)
	check(player.is_in_space() and _state.biome == PatternGenerator.Biome.SPACE, "a Paçoca não está na pista do espaço")


## Vai até o fim da fase secreta e volta ao mesmo ponto da cidade, com o prêmio.
func test_space_and_back() -> void:
	await _start_game_at(1650.0)
	var player := _player()
	await _hit_portal()
	var city_distance: float = _state.distance
	var segment: Node = player.segment
	var spot: float = player.distance_on_segment
	var city_spot: float = player._city_distance
	check(spot < 2.0, "a fase secreta não começou do começo")
	check(not _save.owns(ShopCatalog.ASTRONAUT_HELMET), "o capacete já estava desbloqueado")
	var widest := 0.0
	for i in 60 * 120:
		if not _state.in_space:
			break
		_state.activate_boost()
		check(absf(player.distance_on_segment - _state.space_distance) < 1.5, "a Paçoca e a distância do espaço se separaram")
		widest = maxf(widest, player.global_basis.y.angle_to(Vector3.UP))
		await physics_frame
	check(widest > PI * 0.95, "a pista não ficou de cabeça para baixo")
	check(not _state.in_space, "a fase secreta não acabou")
	check(_save.owns(ShopCatalog.ASTRONAUT_HELMET) and _save.accessory == ShopCatalog.ASTRONAUT_HELMET, "faltou o capacete de astronauta")
	check(_state.biome == PatternGenerator.Biome.CITY, "não voltou para o centro")
	check(player.segment == segment and is_equal_approx(player.distance_on_segment, city_spot), "voltou em outro ponto da cidade")
	check(is_equal_approx(_state.distance, city_distance), "a distância da corrida mudou no espaço")
	check(_state.lives.left == Lives.MAX_LIVES, "a fase secreta mexeu nas vidas")
	await _frames(int(_state.SPACE_RETURN_DELAY * 60.0) + 10)
	check(_state.state == _state.State.RUNNING, "a corrida não continuou depois do espaço")
	check(_state.distance > city_distance, "a Paçoca não saiu do lugar depois do espaço")
	check(current_scene.get_node_or_null("SpaceTrack") == null, "a pista do espaço ficou para trás")
	check(not _state.enter_space(), "deu para entrar duas vezes na mesma corrida")


## Bater no espaço só volta para a cidade: não gasta vida nem dá o capacete.
func test_space_failure_costs_no_life() -> void:
	_save.reset_progress()
	await _start_game_at(1650.0)
	await _hit_portal()
	_player()._die("crash")
	check(_state.state == _state.State.RESPAWNING, "bater no espaço não parou a corrida")
	await _frames(int((_state.RESPAWN_DELAY + _state.SPACE_RETURN_DELAY) * 60.0) + 15)
	check(_state.state == _state.State.RUNNING and not _state.in_space, "não voltou para a cidade depois de bater no espaço")
	check(_player().mode != _player().Mode.DEAD, "a Paçoca voltou caída")
	check(_player()._visual.transform.is_equal_approx(Transform3D.IDENTITY), "a Paçoca voltou fora do lugar depois de bater")
	check(_state.lives.left == Lives.MAX_LIVES, "bater no espaço gastou uma vida")
	check(not _save.owns(ShopCatalog.ASTRONAUT_HELMET), "ganhou o capacete sem terminar")


## Sem pular, ela cai no primeiro vão da pista inteira; pulando na hora, passa.
func test_space_fall() -> void:
	for jump: bool in [false, true]:
		await _start_game_at(1650.0)
		await _hit_portal()
		var player := _player()
		var path: SpacePath = player._space.path
		var gap: SpacePath.Row
		for row in path.rows:
			if row.kind == SpacePath.RowKind.GAP:
				gap = row
				break
		path.rows.assign([gap])
		for obstacle in get_nodes_in_group("obstacles"):
			if player._space.is_ancestor_of(obstacle):
				obstacle.queue_free()
		await _frames(1)
		player.distance_on_segment = gap.s - 5.0
		_state.space_distance = gap.s - 5.0
		while player.distance_on_segment < gap.s - 1.0:
			await physics_frame
		if jump:
			player._jump()
		await _frames(90)
		if jump:
			check(_state.state == _state.State.RUNNING and _state.in_space, "caiu no vão mesmo pulando")
		else:
			check(_state.last_end_reason == "space", "atravessou o vão sem pular")


## Um jogador automático, sem nenhum item, termina a fase nas velocidades mais
## baixa e mais alta: nenhum sorteio deixa a pista impossível.
func test_space_can_be_finished() -> void:
	for speed: float in [_state.START_SPEED, _state.MAX_SPEED, _state.MAX_SPEED, _state.MAX_SPEED]:
		await _start_game_at(1650.0)
		await _hit_portal()
		var player := _player()
		var path: SpacePath = player._space.path
		var next := 0
		var acted := false
		var solved := [0]
		var on_answered := func(challenge: RefCounted, correct: bool) -> void:
			check(correct and challenge is TimesTable.Question, "resposta certa não abriu o portão")
			solved[0] += 1
		_state.challenge_answered.connect(on_answered)
		while _state.in_space and _state.state == _state.State.RUNNING:
			_state.speed = speed
			var s: float = player.distance_on_segment
			while next < path.rows.size() and s > path.rows[next].s + path.rows[next].length + 0.7:
				next += 1
				acted = false
			if next < path.rows.size():
				var row := path.rows[next]
				if row.lanes.has(false):
					var free := row.lanes.find(false)
					if row.kind == SpacePath.RowKind.GATES:
						# só sabe a resposta depois que a conta aparece
						free = _state.challenge.correct_lane if _state.challenge != null else player.lane
					if player.lane != free:
						player._steer(signi(free - player.lane))
				elif not acted and s > row.s + row.length / 2.0 - speed * 0.28:
					acted = true
					if row.kind == SpacePath.RowKind.LASER_HIGH:
						player._slide()
					else:
						player._jump()
			await physics_frame
		_state.challenge_answered.disconnect(on_answered)
		check(solved[0] == SpacePath.GATE_DISTANCES.size(), "%d contas respondidas na fase" % solved[0])
		check(_state.words_right == 0, "conta de tabuada contou como palavra")
		check(not _state.in_space and _state.last_end_reason == "", "a %.0f m/s a fase parou em %.0f m (%s)" % [speed, _state.space_distance, _state.last_end_reason])


## Portão errado acaba a fase sem gastar vida, e a palavra da cidade que estava
## na tela volta do jeito que era.
func test_times_table_gates() -> void:
	await _start_game_at(1650.0)
	var word := WordBank.new().make_challenge(0)
	_state.show_challenge(word)
	await _hit_portal()
	check(_state.challenge == null, "a palavra da cidade foi para o espaço")
	var player := _player()
	var gates: SpacePath.Row
	for row in player._space.path.rows:
		if row.kind == SpacePath.RowKind.GATES:
			gates = row
			break
	player.distance_on_segment = gates.s - 15.0
	_state.space_distance = gates.s - 15.0
	await _frames(3)
	check(_state.challenge is TimesTable.Question, "a conta não apareceu antes dos portões")
	player.lane = (_state.challenge.correct_lane + 1) % 3
	player._previous_lane = player.lane
	player.lateral = PatternGenerator.lane_x(player.lane)
	await _frames(120)
	check(_state.last_end_reason == "wrong", "o portão errado deixou passar")
	await _frames(int((_state.RESPAWN_DELAY + _state.SPACE_RETURN_DELAY) * 60.0))
	check(not _state.in_space and _state.lives.left == Lives.MAX_LIVES, "errar a conta gastou uma vida")
	check(_state.challenge == word, "a palavra da cidade se perdeu no espaço")


## Botão Voltar do Android: pausa a corrida e fecha a loja, sem sair do jogo.
func test_android_back_button() -> void:
	await _start_game()
	var hud := current_scene.get_node("Hud")
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(_state.state == _state.State.PAUSED, "o botão Voltar não pausou a corrida")
	_state.go_to_menu()
	hud._shop.open()
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not hud._shop.visible and not _state.menu_overlay, "o botão Voltar não fechou a loja")
