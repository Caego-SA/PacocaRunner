extends CanvasLayer
## Interface: pontos, biscoitos, ímã, recorde, pausa, desafio de ortografia
## e mensagens de início e fim.
## Só lê o GameState e o SaveManager pelos sinais.

const MSG_MENU := "Paçoca Adventure\n\nToque na tela ou aperte Espaço para correr\n\nDeslize para os lados: troca de faixa e vira nas curvas\nPara cima: pula · Para baixo: desliza\n\nComplete a palavra: passe pelo portão com a letra certa!"
const MSG_PAUSED := "Pausado\n\nToque em II ou aperte Esc para continuar"
const MSG_GAME_OVER := "%s\n%s\n\nPontos: %d · Recorde: %d\nDistância: %d m%s\n\nToque ou aperte Espaço para correr de novo"
const SPEED_LINES_FADE := 0.35 ## segundos para os riscos do turbo aparecerem ou sumirem
const MSG_WORDS := "\nPalavras certas: %d · Recorde: %d"
const MSG_WORDS_RECORD := "\nNovo recorde de palavras: %d!"
const MSG_RECORDS := "Recorde: %d · Palavras: %d"
const MSG_DISTANCE := "%d m"
const MSG_WRONG := "Ops! O certo é %s."
const HINT_ASK := "Complete a palavra"
const HINT_RIGHT := "Isso! +%d"
const HINT_WRONG := "O certo é"
const COLOR_WORD := Color(1, 1, 1)
const COLOR_RIGHT := Color("#7BE08F")
const COLOR_WRONG := Color("#FF8A80")
const COLOR_HINT := Color("#FFD999")
const POP_TIME := 0.25
const RIGHT_SHOW_TIME := 1.2 ## a palavra certa fica na tela antes de sumir
const END_REASONS := {
	"crash": "A Paçoca bateu!",
	"wall": "Faltou virar na curva!",
	"fall": "A Paçoca caiu no canal!",
	"pit": "A Paçoca caiu num buraco!",
	"wrong": "Portão errado!",
}

@onready var _score_label: Label = %ScoreLabel
@onready var _coins_label: Label = %CoinsLabel
@onready var _record_label: Label = %RecordLabel
@onready var _message_panel: PanelContainer = %MessagePanel
@onready var _message_label: Label = %MessageLabel
@onready var _pause_button: Button = %PauseButton
@onready var _magnet_pill: PanelContainer = %MagnetPill
@onready var _magnet_bar: ProgressBar = %MagnetBar
@onready var _boost_pill: PanelContainer = %BoostPill
@onready var _boost_bar: ProgressBar = %BoostBar
@onready var _speed_lines: ColorRect = %SpeedLines
@onready var _words_label: Label = %WordsLabel
@onready var _distance_label: Label = %DistanceLabel
@onready var _challenge_panel: PanelContainer = %ChallengePanel
@onready var _challenge_hint: Label = %ChallengeHint
@onready var _challenge_word: Label = %ChallengeWord

var _missed_word := ""
var _hide_tween: Tween
var _lines_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.score_changed.connect(_on_score_changed)
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.state_changed.connect(_on_state_changed)
	GameState.run_ended.connect(_on_run_ended)
	GameState.magnet_changed.connect(_on_magnet_changed)
	GameState.boost_changed.connect(_on_boost_changed)
	(_speed_lines.material as ShaderMaterial).set_shader_parameter(&"intensity", 0.0)
	GameState.challenge_shown.connect(_on_challenge_shown)
	GameState.challenge_answered.connect(_on_challenge_answered)
	SaveManager.high_score_changed.connect(_on_high_score_changed)
	SaveManager.best_words_changed.connect(_on_high_score_changed)
	GameState.words_changed.connect(_on_words_changed)
	GameState.distance_changed.connect(_on_distance_changed)
	_pause_button.pressed.connect(GameState.toggle_pause)
	_pause_button.pressed.connect(AudioManager.play.bind(&"tap", 0.0, 1.0))
	_on_score_changed(GameState.score)
	_on_coins_changed(GameState.coins)
	_on_words_changed(GameState.words_right)
	_on_distance_changed(int(GameState.distance))
	_on_high_score_changed(SaveManager.high_score)
	_on_state_changed(GameState.state)


func _process(_delta: float) -> void:
	if _magnet_pill.visible:
		_magnet_bar.value = GameState.magnet_time_left / GameState.MAGNET_DURATION
	if _boost_pill.visible:
		_boost_bar.value = GameState.boost_time_left / GameState.BOOST_DURATION


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		GameState.toggle_pause()
		get_viewport().set_input_as_handled()


func _on_score_changed(score: int) -> void:
	_score_label.text = "%d" % score


func _on_coins_changed(coins: int) -> void:
	_coins_label.text = "%d" % coins


func _on_magnet_changed(active: bool) -> void:
	_magnet_pill.visible = active


func _on_boost_changed(active: bool) -> void:
	_boost_pill.visible = active
	if _lines_tween:
		_lines_tween.kill()
	var lines := _speed_lines.material as ShaderMaterial
	if active:
		_speed_lines.visible = true
	_lines_tween = create_tween()
	_lines_tween.tween_method(func(v: float) -> void: lines.set_shader_parameter(&"intensity", v),
		float(lines.get_shader_parameter(&"intensity")), 1.0 if active else 0.0, SPEED_LINES_FADE)
	if not active:
		_lines_tween.tween_callback(_speed_lines.hide)


func _on_challenge_shown(challenge: WordBank.Challenge) -> void:
	_show_challenge(HINT_ASK, COLOR_HINT, challenge.display(), COLOR_WORD)


func _on_challenge_answered(challenge: WordBank.Challenge, correct: bool) -> void:
	if correct:
		_show_challenge(HINT_RIGHT % GameState.CHALLENGE_BONUS, COLOR_RIGHT, challenge.full_word(), COLOR_RIGHT)
	else:
		_missed_word = challenge.full_word()
		_show_challenge(HINT_WRONG, COLOR_WRONG, _missed_word, COLOR_WRONG)
	# com a cenoura a corrida segue mesmo errando: o quadro some sozinho
	_hide_tween = create_tween()
	_hide_tween.tween_interval(RIGHT_SHOW_TIME)
	_hide_tween.tween_property(_challenge_panel, "modulate:a", 0.0, POP_TIME)
	_hide_tween.tween_callback(_challenge_panel.hide)


## Mostra o quadro do desafio com um pulinho de entrada.
func _show_challenge(hint: String, hint_color: Color, word: String, word_color: Color) -> void:
	if _hide_tween:
		_hide_tween.kill()
	_challenge_hint.text = hint
	_challenge_hint.add_theme_color_override("font_color", hint_color)
	_challenge_word.text = word
	_challenge_word.add_theme_color_override("font_color", word_color)
	_challenge_panel.modulate.a = 1.0
	_challenge_panel.show()
	_challenge_panel.pivot_offset = _challenge_panel.size / 2.0
	_challenge_panel.scale = Vector2.ONE * 0.6
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_challenge_panel, "scale", Vector2.ONE, POP_TIME)


## Recorde de pontos ou de palavras mudou: mostra os dois.
func _on_high_score_changed(_value: int) -> void:
	_record_label.text = MSG_RECORDS % [SaveManager.high_score, SaveManager.best_words]


func _on_distance_changed(meters: int) -> void:
	_distance_label.text = MSG_DISTANCE % meters


func _on_words_changed(words: int) -> void:
	_words_label.text = "%d" % words


func _on_state_changed(state: GameState.State) -> void:
	_pause_button.visible = state == GameState.State.RUNNING or state == GameState.State.PAUSED
	# os riscos do turbo param na pausa e voltam junto com a corrida
	_speed_lines.visible = state == GameState.State.RUNNING and GameState.is_boost_active()
	if state == GameState.State.MENU:
		_challenge_panel.hide()
		_missed_word = ""
	match state:
		GameState.State.MENU:
			_show_message(MSG_MENU)
		GameState.State.RUNNING:
			_message_panel.visible = false
		GameState.State.PAUSED:
			_show_message(MSG_PAUSED)


func _on_run_ended(score: int, is_record: bool, reason: String) -> void:
	var title := "Novo recorde!" if is_record else "Fim da corrida"
	var cause: String = END_REASONS.get(reason, "")
	if reason == "wrong" and not _missed_word.is_empty():
		cause = MSG_WRONG % _missed_word
	_challenge_panel.hide()
	var words := MSG_WORDS % [GameState.words_right, SaveManager.best_words]
	if GameState.words_record:
		words = MSG_WORDS_RECORD % GameState.words_right
	_show_message(MSG_GAME_OVER % [cause, title, score, SaveManager.high_score, int(GameState.distance), words])


func _show_message(text: String) -> void:
	_message_label.text = text
	_message_panel.visible = true
