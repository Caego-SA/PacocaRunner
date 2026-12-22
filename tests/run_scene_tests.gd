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
	await test_rain_stops_on_restart()
	await test_coins_after_the_end()
	await test_lost_touch()
	await test_stumble_leaves_the_obstacle()
	await test_boost_ends_over_the_canal()
	await test_pause_when_leaving_the_game()
	await test_android_back_button()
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


## Saiu do jogo (ligação, outra aba, outra janela): a corrida pausa sozinha.
func test_pause_when_leaving_the_game() -> void:
	await _start_game()
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(_state.state == _state.State.PAUSED, "a corrida continuou sem o jogador")
	if _state.state == _state.State.PAUSED:
		_state.toggle_pause()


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
