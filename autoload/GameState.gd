extends Node
## Estado global da corrida: pontos, velocidade e fase do jogo.
## As outras partes reagem aos sinais; ninguém altera estes valores direto.

signal state_changed(new_state: State)
signal score_changed(score: int)
signal coins_changed(coins: int)
signal speed_changed(speed: float)
signal run_ended(final_score: int, is_record: bool, reason: String)
signal stumbled
## O ímã de petiscos ligou (true) ou acabou (false).
signal magnet_changed(active: bool)
## A supervelocidade da cenoura ligou (true) ou acabou (false).
signal boost_changed(active: bool)
## Apareceu um desafio de ortografia (WordBank.Challenge) à frente.
signal challenge_shown(challenge: WordBank.Challenge)
## A Paçoca passou pelos portões: acertou (true) ou errou (false).
signal challenge_answered(challenge: WordBank.Challenge, correct: bool)
signal words_changed(words_right: int)
## Metros corridos (inteiros), a cada metro.
signal distance_changed(meters: int)
## A Paçoca entrou em outro cenário (PatternGenerator.Biome).
signal biome_changed(biome: int)
## Mudou quantos super giros a Paçoca tem guardados.
signal spin_charges_changed(charges: int)
## Pegou uma maçã: mais um super giro guardado.
signal spin_charge_added
## A Paçoca começou uma cambalhota do super giro.
signal spin_started
## O escudo aguentou uma batida no lugar da Paçoca.
signal shield_used
## A Paçoca pegou um escudo na pista. stored é false se o estoque já estava cheio.
signal shield_collected(stored: bool)
## Mudou o número de vidas da corrida.
signal lives_changed(lives: int)
## A Paçoca bateu mas ainda tem vidas: daqui a RESPAWN_DELAY segundos ela volta
## Lives.RESPAWN_BACK metros antes. reason é a mesma de end_run().
signal life_lost(reason: String, lives_left: int)
## A Paçoca acertou a caçamba do portal: começou a fase secreta no espaço.
signal space_entered
## A fase secreta acabou: chegou ao portal de saída (completed) ou não (reason,
## como em end_run()). Daqui a pouco ela volta para a cidade.
signal space_ended(completed: bool, reason: String)
## Voltou para o ponto da cidade em que estava; já volta a correr.
signal space_left
## Metros corridos na fase secreta (inteiros), a cada metro.
signal space_distance_changed(meters: int)

## RESPAWNING: perdeu uma vida (ou está voltando do espaço) e espera para correr de novo.
enum State { MENU, RUNNING, PAUSED, GAME_OVER, RESPAWNING }

const START_SPEED := 10.0 ## m/s no início da corrida
const MAX_SPEED := 25.0 ## teto de velocidade
const ACCELERATION := 0.15 ## m/s ganhos por segundo
const COIN_SCORE := 10 ## pontos por biscoito
const STUMBLE_SLOWDOWN := 0.85 ## o tropeço tira 15% da velocidade
const MAGNET_DURATION := 8.0 ## segundos que o ímã de petiscos dura (sem melhoria)
const BOOST_DURATION := 5.0 ## segundos de supervelocidade da cenoura (sem melhoria)
const BOOST_SPEED_FACTOR := 2.0 ## quanto mais rápido a Paçoca corre com a cenoura
## Maçã: cada uma guarda um super giro. Quando o jogador quiser, um toque gasta
## um giro e a Paçoca dá uma cambalhota rápida para frente que destrói o
## obstáculo em que ela encostar.
const SPIN_ROLL_TIME := 0.5 ## segundos de cada cambalhota
const SPIN_DASH_FACTOR := 1.6 ## quanto mais rápido ela avança rolando
const CHALLENGE_BONUS := 50 ## pontos por palavra certa
const RESPAWN_DELAY := 1.4 ## segundos mostrando a batida antes de voltar a correr
const SPACE_RETURN_DELAY := 1.2 ## segundos parada na cidade, ao voltar do espaço, para o jogador se achar
const RESPAWN_SPEED_FACTOR := 0.85 ## ao voltar depois de perder uma vida, perde 15% da velocidade

var state: State = State.MENU
var speed: float = START_SPEED
var distance: float = 0.0
var coins: int = 0
var score: int = 0
var run_time: float = 0.0
var last_end_reason: String = ""
## Segundos restantes do ímã de petiscos (0 = desligado).
var magnet_time_left: float = 0.0
## Segundos restantes da supervelocidade da cenoura (0 = desligada).
var boost_time_left: float = 0.0
## Super giros guardados (um por maçã), gastos um por toque.
var spin_charges: int = 0
## Segundos restantes da cambalhota em andamento (0 = não está rolando).
var roll_time_left: float = 0.0
## Desafio de ortografia na tela (WordBank.Challenge), ou null.
var challenge: WordBank.Challenge
## Palavras acertadas nesta corrida.
var words_right: int = 0
## A corrida que acabou bateu o recorde de palavras certas.
var words_record: bool = false
var _bonus_score := 0
## Cenário onde a Paçoca está (PatternGenerator.Biome).
var biome: int = PatternGenerator.Biome.TOWN
var _last_meters := 0
## Vidas da corrida (Lives); acabou a última, acaba a corrida.
var lives := Lives.new()
## Metros da largada em que a pista nova começa (0 na corrida nova; depois de
## perder uma vida, o ponto de volta). O TrackManager monta a pista a partir daqui.
var track_start: float = 0.0
## Maior distância já alcançada na corrida: os pontos de distância contam
## só ela, para refazer o trecho depois de perder uma vida não valer de novo.
var _best_distance := 0.0
var _resume := false
## A Paçoca está na fase secreta. A distância da corrida fica parada enquanto
## isso; os metros de lá contam em space_distance (e valem pontos).
var in_space := false
## Já entrou no portal nesta corrida: só dá para entrar uma vez.
var space_visited := false
var space_distance: float = 0.0
## Palavra que estava na tela ao entrar no portal: volta junto com a cidade.
var _city_challenge: WordBank.Challenge
var _city_biome: int = PatternGenerator.Biome.CITY

var _autostart := false
## Loja ou álbum aberto por cima do menu: Espaço e toques não começam a corrida.
var menu_overlay := false


## Saiu do jogo no meio da corrida (ligação, outra aba, outra janela): pausa.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if state == State.RUNNING:
			toggle_pause()


## No passo da física, como a Paçoca: a distância contada aqui e a que ela anda
## na pista ficam iguais mesmo quando o aparelho engasga.
func _physics_process(delta: float) -> void:
	if state != State.RUNNING:
		return
	run_time += delta
	if in_space:
		_advance_in_space(delta)
	else:
		distance += move_speed() * delta
		_best_distance = maxf(_best_distance, distance)
		if int(distance) != _last_meters:
			_last_meters = int(distance)
			distance_changed.emit(_last_meters)
	var new_speed := minf(speed + ACCELERATION * delta, MAX_SPEED)
	if not is_equal_approx(new_speed, speed):
		speed = new_speed
		speed_changed.emit(speed)
	_update_score()
	if magnet_time_left > 0.0:
		magnet_time_left = maxf(magnet_time_left - delta, 0.0)
		if magnet_time_left == 0.0:
			magnet_changed.emit(false)
	if boost_time_left > 0.0:
		boost_time_left = maxf(boost_time_left - delta, 0.0)
		if boost_time_left == 0.0:
			boost_changed.emit(false)
	if roll_time_left > 0.0:
		roll_time_left = maxf(roll_time_left - delta, 0.0)


func _advance_in_space(delta: float) -> void:
	var before := int(space_distance)
	space_distance = minf(space_distance + move_speed() * delta, SpacePath.LENGTH)
	if int(space_distance) != before:
		space_distance_changed.emit(int(space_distance))


## Dificuldade de 0 a 1, proporcional à velocidade atual.
func difficulty() -> float:
	return inverse_lerp(START_SPEED, MAX_SPEED, speed)


func go_to_menu() -> void:
	_reset()
	_set_state(State.MENU)


func start_run() -> void:
	_reset()
	menu_overlay = false
	_set_state(State.RUNNING)
	if SaveManager.use_item(ShopCatalog.TURBO_START_ITEM):
		activate_boost()


## Recarrega a cena e começa a corrida direto, sem passar pelo menu.
func restart() -> void:
	_autostart = true
	track_start = 0.0
	biome = PatternGenerator.Biome.TOWN # a cena nova já nasce no calçadão
	get_tree().paused = false
	get_tree().reload_current_scene()


## A cena foi recarregada depois de perder uma vida: a corrida continua.
func consume_resume() -> bool:
	var value := _resume
	_resume = false
	return value


## Volta a correr no ponto de volta, mantendo pontos, biscoitos e palavras.
func resume_run() -> void:
	menu_overlay = false
	_set_state(State.RUNNING)
	distance_changed.emit(_last_meters)
	speed_changed.emit(speed)
	lives_changed.emit(lives.left)


func consume_autostart() -> bool:
	var value := _autostart
	_autostart = false
	return value


## Biscoito que ainda voava para a Paçoca (ímã) no fim da corrida não conta:
## o total já foi para o banco.
func add_coin() -> void:
	if state != State.RUNNING:
		return
	coins += 1
	coins_changed.emit(coins)
	_update_score()


func set_menu_overlay(open: bool) -> void:
	menu_overlay = open


## Duração do ímã e da cenoura, com as melhorias compradas na loja.
func magnet_duration() -> float:
	return ShopCatalog.magnet_duration(MAGNET_DURATION, SaveManager.upgrade_level(ShopCatalog.MAGNET_UPGRADE))


func boost_duration() -> float:
	return ShopCatalog.carrot_duration(BOOST_DURATION, SaveManager.upgrade_level(ShopCatalog.CARROT_UPGRADE))


func coin_score() -> int:
	return ShopCatalog.coin_score(COIN_SCORE, SaveManager.upgrade_level(ShopCatalog.COIN_UPGRADE))


## Pegou um escudo na pista: vai para o mesmo estoque dos comprados na loja.
func collect_shield() -> void:
	shield_collected.emit(SaveManager.add_item(ShopCatalog.SHIELD_ITEM))


## A Paçoca ia bater: se tiver um escudo, ele quebra no lugar dela.
func try_shield() -> bool:
	if state != State.RUNNING or not SaveManager.use_item(ShopCatalog.SHIELD_ITEM):
		return false
	shield_used.emit()
	return true


## Velocidade com que a Paçoca anda agora (a da corrida, mais com a cenoura
## e mais ainda no meio de uma cambalhota do super giro).
func move_speed() -> float:
	var value := speed * BOOST_SPEED_FACTOR if is_boost_active() else speed
	return value * SPIN_DASH_FACTOR if is_rolling() else value


func is_boost_active() -> bool:
	return boost_time_left > 0.0


## Pegou a cenoura: supervelocidade por boost_duration() segundos (outra renova o tempo).
func activate_boost() -> void:
	var was_active := is_boost_active()
	boost_time_left = boost_duration()
	if not was_active:
		boost_changed.emit(true)


func is_rolling() -> bool:
	return roll_time_left > 0.0


## Progresso da cambalhota atual, de 0 (começo) a 1 (fim).
func roll_progress() -> float:
	return 1.0 - roll_time_left / SPIN_ROLL_TIME


## Pegou a maçã: guarda mais um super giro, sem prazo para usar.
func add_spin_charge() -> void:
	spin_charges += 1
	spin_charge_added.emit()
	spin_charges_changed.emit(spin_charges)


## O jogador tocou na tela: gasta um super giro e começa a cambalhota, se
## tiver algum guardado e ela não estiver no meio de outra. Devolve se começou.
func start_roll() -> bool:
	if state != State.RUNNING or spin_charges <= 0 or is_rolling():
		return false
	spin_charges -= 1
	roll_time_left = SPIN_ROLL_TIME
	spin_charges_changed.emit(spin_charges)
	spin_started.emit()
	return true


func is_magnet_active() -> bool:
	return magnet_time_left > 0.0


## Pegou o ímã de petiscos: liga por magnet_duration() segundos (outro ímã renova o tempo).
func activate_magnet() -> void:
	var was_active := is_magnet_active()
	magnet_time_left = magnet_duration()
	if not was_active:
		magnet_changed.emit(true)


func enter_biome(new_biome: int) -> void:
	if new_biome == biome:
		return
	biome = new_biome
	biome_changed.emit(biome)


func show_challenge(new_challenge: WordBank.Challenge) -> void:
	if state != State.RUNNING:
		return
	challenge = new_challenge
	challenge_shown.emit(challenge)


## A Paçoca passou pelos portões do desafio. Errar não acaba a corrida
## sozinho: quem chama end_run("wrong") é a Paçoca, ao bater no portão.
func answer_challenge(answered: WordBank.Challenge, correct: bool) -> void:
	if state != State.RUNNING:
		return
	if correct:
		if answered.is_word():
			words_right += 1
			SaveManager.add_album_word(answered.full_word())
			words_changed.emit(words_right)
		_bonus_score += CHALLENGE_BONUS
		_update_score()
	challenge_answered.emit(answered, correct)
	if answered == challenge:
		challenge = null


## Raspão de lado: a Paçoca perde um pouco de velocidade.
func stumble() -> void:
	speed = maxf(START_SPEED, speed * STUMBLE_SLOWDOWN)
	speed_changed.emit(speed)
	stumbled.emit()


## reason: "crash" (bateu), "wall" (não virou), "fall" (caiu no canal),
## "pit" (caiu num buraco), "wrong" (portão com a grafia errada).
## Se ainda sobrar vida, a corrida não acaba: a Paçoca volta um pouco atrás.
func end_run(reason: String = "crash") -> void:
	if state != State.RUNNING:
		return
	last_end_reason = reason
	if in_space:
		# bater no espaço não gasta vida: só acaba a fase secreta
		_end_space(false, reason)
		return
	if lives.lose():
		_lose_life(reason)
		return
	lives_changed.emit(lives.left)
	_set_state(State.GAME_OVER)
	_stop_magnet()
	_stop_boost()
	_stop_spin()
	SaveManager.add_coins(coins)
	words_record = SaveManager.submit_words(words_right)
	var is_record := SaveManager.submit_score(score)
	run_ended.emit(score, is_record, reason)


## Acertou a caçamba do portal. Devolve se a fase secreta começou.
func enter_space() -> bool:
	if state != State.RUNNING or space_visited:
		return false
	in_space = true
	space_visited = true
	space_distance = 0.0
	_city_biome = biome
	_city_challenge = challenge
	challenge = null
	space_entered.emit()
	enter_biome(PatternGenerator.Biome.SPACE)
	space_distance_changed.emit(0)
	return true


## Chegou ao portal de saída: ganha o capacete de astronauta.
func finish_space() -> void:
	if state == State.RUNNING and in_space:
		_end_space(true, "")


func _end_space(completed: bool, reason: String) -> void:
	_set_state(State.RESPAWNING)
	space_ended.emit(completed, reason)
	if completed:
		SaveManager.unlock_accessory(ShopCatalog.ASTRONAUT_HELMET)
	else:
		speed = maxf(START_SPEED, speed * RESPAWN_SPEED_FACTOR)
		speed_changed.emit(speed)
		await get_tree().create_timer(RESPAWN_DELAY).timeout
		if state != State.RESPAWNING or not in_space:
			return
	in_space = false
	challenge = _city_challenge
	_city_challenge = null
	space_left.emit()
	enter_biome(_city_biome)
	distance_changed.emit(_last_meters)
	await get_tree().create_timer(SPACE_RETURN_DELAY).timeout
	if state == State.RESPAWNING and not in_space:
		_set_state(State.RUNNING)


func _lose_life(reason: String) -> void:
	challenge = null
	_set_state(State.RESPAWNING)
	_stop_magnet()
	_stop_boost()
	_stop_spin(false)
	lives_changed.emit(lives.left)
	life_lost.emit(reason, lives.left)
	await get_tree().create_timer(RESPAWN_DELAY).timeout
	if state == State.RESPAWNING:
		_respawn()


## Recarrega a cena com a pista começando Lives.RESPAWN_BACK metros antes da batida.
func _respawn() -> void:
	distance = Lives.respawn_distance(distance)
	track_start = distance
	_last_meters = int(distance)
	speed = maxf(START_SPEED, speed * RESPAWN_SPEED_FACTOR)
	# a cena nova já nasce no cenário do ponto de volta
	biome = PatternGenerator.biome_at(track_start)
	_resume = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func toggle_pause() -> void:
	if state == State.RUNNING:
		_set_state(State.PAUSED)
	elif state == State.PAUSED:
		_set_state(State.RUNNING)


func _reset() -> void:
	speed = START_SPEED
	distance = 0.0
	_best_distance = 0.0
	in_space = false
	_city_challenge = null
	space_visited = false
	space_distance = 0.0
	track_start = 0.0
	lives.refill()
	lives_changed.emit(lives.left)
	coins = 0
	score = 0
	run_time = 0.0
	last_end_reason = ""
	challenge = null
	words_right = 0
	words_record = false
	_bonus_score = 0
	_last_meters = 0
	distance_changed.emit(0)
	if biome != PatternGenerator.Biome.TOWN:
		biome = PatternGenerator.Biome.TOWN
		biome_changed.emit(biome)
	_stop_magnet()
	_stop_boost()
	_stop_spin()
	speed_changed.emit(speed)
	coins_changed.emit(coins)
	score_changed.emit(score)
	words_changed.emit(words_right)


func _stop_boost() -> void:
	if is_boost_active():
		boost_time_left = 0.0
		boost_changed.emit(false)


## Para a cambalhota em andamento. Com clear_charges, joga fora os giros
## guardados (fim e começo da corrida); ao perder uma vida eles ficam.
func _stop_spin(clear_charges: bool = true) -> void:
	roll_time_left = 0.0
	if clear_charges and spin_charges > 0:
		spin_charges = 0
		spin_charges_changed.emit(spin_charges)


func _stop_magnet() -> void:
	if is_magnet_active():
		magnet_time_left = 0.0
		magnet_changed.emit(false)


func _update_score() -> void:
	var new_score := int(_best_distance) + int(space_distance) + coins * coin_score() + _bonus_score
	if new_score != score:
		score = new_score
		score_changed.emit(score)


func _set_state(new_state: State) -> void:
	state = new_state
	get_tree().paused = state == State.PAUSED
	state_changed.emit(state)
