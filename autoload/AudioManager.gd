extends Node
## Toca os efeitos sonoros e a música. Reage aos sinais do GameState
## (biscoitos, ímã, cenoura, maçã e cambalhota, tropeço, desafio de ortografia, batida, estado); a Paçoca chama play() para
## pulo, deslize e troca de faixa. Os sons saem de tools/audio/build_sounds.py.

const SFX_PLAYERS := 8
const SFX := {
	&"coin": preload("res://assets/audio/sfx/coin.wav"),
	&"jump": preload("res://assets/audio/sfx/jump.wav"),
	&"slide": preload("res://assets/audio/sfx/slide.wav"),
	&"lane": preload("res://assets/audio/sfx/lane.wav"),
	&"magnet": preload("res://assets/audio/sfx/magnet.wav"),
	&"magnet_end": preload("res://assets/audio/sfx/magnet_end.wav"),
	&"stumble": preload("res://assets/audio/sfx/stumble.wav"),
	&"crash": preload("res://assets/audio/sfx/crash.wav"),
	&"record": preload("res://assets/audio/sfx/record.wav"),
	&"tap": preload("res://assets/audio/sfx/tap.wav"),
	&"challenge": preload("res://assets/audio/sfx/challenge.wav"),
	&"correct": preload("res://assets/audio/sfx/correct.wav"),
	&"wrong": preload("res://assets/audio/sfx/wrong.wav"),
	&"boost": preload("res://assets/audio/sfx/boost.wav"),
	&"smash": preload("res://assets/audio/sfx/smash.wav"),
	&"apple": preload("res://assets/audio/sfx/apple.wav"),
	&"shield": preload("res://assets/audio/sfx/shield.wav"),
	&"spin": preload("res://assets/audio/sfx/spin.wav"),
	&"portal": preload("res://assets/audio/sfx/portal.wav"),
}
## Em loop: o .import da música liga a repetição.
const MUSIC_RUN := preload("res://assets/audio/music/corrida.ogg")
## Tema da fase secreta, também em loop.
const MUSIC_SPACE := preload("res://assets/audio/music/espaco.ogg")
## Barulho de chuva em loop no calçadão com chuva (o .import liga a repetição).
const AMBIENCE_RAIN := preload("res://assets/audio/ambience/chuva.ogg")
const RAIN_DB := -6.0 ## a chuva fica um pouco abaixo dos efeitos
const RAIN_FADE_TIME := 2.5 ## segundos para a chuva entrar ou sair
## Volume da música fora da corrida (menu, pausa, fim), em dB a menos.
const MUSIC_QUIET_DB := -8.0
const MUSIC_FADE_TIME := 0.6 ## segundos para a música subir ou descer
## Biscoitos seguidos sobem o tom, como uma escadinha.
const COIN_STREAK_WINDOW := 0.45 ## segundos entre biscoitos para contar como sequência
const COIN_STREAK_STEP := 0.04 ## tom a mais por biscoito da sequência
const COIN_STREAK_MAX := 0.4
## Dica falada: a voz do sistema lê a palavra do desafio (Windows, Android,
## navegador; no Linux precisa do speech-dispatcher). Sem voz em português, fica quieto.
const VOICE_LANGUAGE := "pt"
const VOICE_DELAY := 0.5 ## segundos depois do toque do desafio
const VOICE_VOLUME := 100
const VOICE_PITCH := 1.1
const VOICE_RATE := 0.85
const RECORD_DELAY := 0.7 ## segundos entre a batida e a fanfarra de recorde
const SPIN_PITCH_VARIATION := 0.06
const MIN_LEVEL := 0.001 ## volume mínimo da música (evita -inf dB)

## Sem placa de som (testes, CI) o Godot usa um driver vazio que nunca
## termina as reproduções, e elas ficam presas na memória ao sair. Ali não toca nada.
var _silent := AudioServer.get_driver_name() == "Dummy"
var _sfx_pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_tween: Tween
var _rain: AudioStreamPlayer
var _rain_tween: Tween
var _raining := false
var _last_coins := 0
var _coin_streak := 0
var _last_coin_time := -10.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in SFX_PLAYERS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_sfx_pool.append(player)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_rain = AudioStreamPlayer.new()
	_rain.stream = AMBIENCE_RAIN
	add_child(_rain)
	GameState.biome_changed.connect(_on_biome_changed)
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.magnet_changed.connect(_on_magnet_changed)
	GameState.stumbled.connect(play.bind(&"stumble", 0.0))
	GameState.boost_changed.connect(_on_boost_changed)
	GameState.spin_power_changed.connect(_on_spin_power_changed)
	GameState.shield_collected.connect(_on_shield_collected)
	GameState.spin_started.connect(play.bind(&"spin", SPIN_PITCH_VARIATION))
	GameState.challenge_shown.connect(_on_challenge_shown)
	GameState.challenge_answered.connect(_on_challenge_answered)
	GameState.run_ended.connect(_on_run_ended)
	GameState.life_lost.connect(_on_life_lost)
	GameState.space_entered.connect(_on_space_entered)
	GameState.space_ended.connect(_on_space_ended)
	GameState.space_left.connect(_on_space_left)
	GameState.state_changed.connect(_on_state_changed)
	SaveManager.audio_options_changed.connect(_on_audio_options_changed)
	_on_state_changed(GameState.state)


## Toca um efeito pelo nome (veja SFX), com uma variação aleatória de tom.
func play(sound: StringName, pitch_variation: float = 0.0, pitch: float = 1.0) -> void:
	play_sfx(SFX.get(sound), pitch_variation, pitch)


func play_sfx(stream: AudioStream, pitch_variation: float = 0.0, pitch: float = 1.0) -> void:
	var level := SaveManager.effective_volume(SaveManager.Channel.SFX)
	if stream == null or _silent or level <= 0.0:
		return
	for player in _sfx_pool:
		if not player.playing:
			player.stream = stream
			player.pitch_scale = pitch + randf_range(-pitch_variation, pitch_variation)
			player.volume_db = linear_to_db(level)
			player.play()
			return


func play_music(stream: AudioStream) -> void:
	if stream == null or _silent or _music.stream == stream:
		return
	_music.stream = stream
	_music.volume_db = _music_db(false)
	_music.play()


func _music_db(quiet: bool) -> float:
	# linear_to_db(0) dá -inf: no mudo a música fica no mínimo (e pausada)
	var level := maxf(SaveManager.effective_volume(SaveManager.Channel.MUSIC), MIN_LEVEL)
	return linear_to_db(level) + (MUSIC_QUIET_DB if quiet else 0.0)


## Volume ou mudo mudou nas opções: a música acompanha na hora.
func _on_audio_options_changed() -> void:
	if _silent:
		return
	if _music_tween:
		_music_tween.kill()
	_music.volume_db = _music_db(GameState.state != GameState.State.RUNNING)
	_music.stream_paused = SaveManager.effective_volume(SaveManager.Channel.MUSIC) <= 0.0
	if _raining:
		_rain.volume_db = _rain_db()
	if SaveManager.is_muted(SaveManager.Channel.VOICE):
		DisplayServer.tts_stop()


## Volume da chuva: segue o volume dos sons do jogo.
func _rain_db() -> float:
	var level := maxf(SaveManager.effective_volume(SaveManager.Channel.SFX), MIN_LEVEL)
	return linear_to_db(level) + RAIN_DB


## Chuva começa ou para aos poucos quando o cenário troca.
func _on_biome_changed(biome: int) -> void:
	if _silent:
		return
	var rainy := PatternGenerator.is_rainy(biome)
	if rainy == _raining:
		return
	_raining = rainy
	if _rain_tween:
		_rain_tween.kill()
	_rain_tween = create_tween()
	if rainy:
		if not _rain.playing:
			_rain.volume_db = linear_to_db(MIN_LEVEL)
			_rain.play()
		_rain_tween.tween_property(_rain, "volume_db", _rain_db(), RAIN_FADE_TIME)
	else:
		_rain_tween.tween_property(_rain, "volume_db", linear_to_db(MIN_LEVEL), RAIN_FADE_TIME)
		_rain_tween.tween_callback(_rain.stop)


func _fade_music(quiet: bool) -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", _music_db(quiet), MUSIC_FADE_TIME)


func _on_state_changed(state: GameState.State) -> void:
	# recomeçar a corrida no meio da fase secreta também volta para a música de sempre
	if not _music.playing or (state == GameState.State.MENU and _music.stream != MUSIC_RUN):
		play_music(MUSIC_RUN)
		_music.stream_paused = SaveManager.effective_volume(SaveManager.Channel.MUSIC) <= 0.0
	_fade_music(state != GameState.State.RUNNING)
	if state == GameState.State.RUNNING:
		# recomeçar ou voltar atrás troca de cenário sem o sinal biome_changed
		_on_biome_changed(GameState.biome)


func _on_coins_changed(coins: int) -> void:
	if coins > _last_coins:
		var now := Time.get_ticks_msec() / 1000.0
		_coin_streak = _coin_streak + 1 if now - _last_coin_time < COIN_STREAK_WINDOW else 0
		_last_coin_time = now
		play(&"coin", 0.0, 1.0 + minf(_coin_streak * COIN_STREAK_STEP, COIN_STREAK_MAX))
	_last_coins = coins


func _on_magnet_changed(active: bool) -> void:
	if active:
		play(&"magnet")
	elif GameState.state == GameState.State.RUNNING:
		play(&"magnet_end")


func _on_run_ended(_score: int, is_record: bool, _reason: String) -> void:
	play(&"crash")
	if is_record:
		await get_tree().create_timer(RECORD_DELAY, true).timeout
		play(&"record")


func _on_life_lost(_reason: String, _lives_left: int) -> void:
	play(&"crash")


func _on_space_entered() -> void:
	play(&"portal")
	play_music(MUSIC_SPACE)


func _on_space_ended(completed: bool, _reason: String) -> void:
	play(&"record" if completed else &"crash")


func _on_space_left() -> void:
	play(&"portal")
	play_music(MUSIC_RUN)


func _on_challenge_shown(challenge: WordBank.Challenge) -> void:
	play(&"challenge")
	if not SaveManager.is_muted(SaveManager.Channel.VOICE):
		get_tree().create_timer(VOICE_DELAY).timeout.connect(speak.bind(challenge.spoken()))


## Lê um texto com a voz do sistema em português, se o aparelho tiver uma.
func speak(text: String) -> void:
	var level := SaveManager.effective_volume(SaveManager.Channel.VOICE)
	var voice := _voice()
	if voice.is_empty() or level <= 0.0:
		return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, voice, int(VOICE_VOLUME * level), VOICE_PITCH, VOICE_RATE)


func _voice() -> String:
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return ""
	var voices := DisplayServer.tts_get_voices_for_language(VOICE_LANGUAGE)
	return voices[0] if not voices.is_empty() else ""


func _on_challenge_answered(_challenge: WordBank.Challenge, correct: bool) -> void:
	play(&"correct" if correct else &"wrong")


func _on_boost_changed(active: bool) -> void:
	if active:
		play(&"boost")
	elif GameState.state == GameState.State.RUNNING:
		play(&"magnet_end")


func _on_shield_collected(_stored: bool) -> void:
	play(&"shield")


func _on_spin_power_changed(active: bool) -> void:
	if active:
		play(&"apple")
	elif GameState.state == GameState.State.RUNNING:
		play(&"magnet_end")
