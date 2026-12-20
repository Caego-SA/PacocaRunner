extends CanvasLayer
## Interface: pontos, biscoitos, recorde, pausa e mensagens de início e fim.
## Só lê o GameState e o SaveManager pelos sinais.

const MSG_MENU := "Aperte Espaço ou toque na tela para correr\n← → trocam de faixa e viram nas curvas · ↑ pula · ↓ desliza"
const MSG_PAUSED := "Pausado\nEsc ou o botão II para continuar"
const MSG_GAME_OVER := "%s\n%s\nPontos: %d · Recorde: %d\nAperte Espaço ou toque para correr de novo"
const END_REASONS := {
	"crash": "A Paçoca bateu!",
	"wall": "Faltou virar na curva!",
	"fall": "A Paçoca caiu no canal!",
	"caught": "A carrocinha pegou a Paçoca!",
}

@onready var _score_label: Label = $ScoreLabel
@onready var _coins_label: Label = $CoinsLabel
@onready var _record_label: Label = $RecordLabel
@onready var _message_label: Label = $MessageLabel
@onready var _pause_button: Button = $PauseButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.score_changed.connect(_on_score_changed)
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.state_changed.connect(_on_state_changed)
	GameState.run_ended.connect(_on_run_ended)
	SaveManager.high_score_changed.connect(_on_high_score_changed)
	_pause_button.pressed.connect(GameState.toggle_pause)
	_on_score_changed(GameState.score)
	_on_coins_changed(GameState.coins)
	_on_high_score_changed(SaveManager.high_score)
	_on_state_changed(GameState.state)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		GameState.toggle_pause()
		get_viewport().set_input_as_handled()


func _on_score_changed(score: int) -> void:
	_score_label.text = "%d pts" % score


func _on_coins_changed(coins: int) -> void:
	_coins_label.text = "Biscoitos: %d" % coins


func _on_high_score_changed(high_score: int) -> void:
	_record_label.text = "Recorde: %d" % high_score


func _on_state_changed(state: GameState.State) -> void:
	_pause_button.visible = state == GameState.State.RUNNING or state == GameState.State.PAUSED
	match state:
		GameState.State.MENU:
			_show_message(MSG_MENU)
		GameState.State.RUNNING:
			_message_label.visible = false
		GameState.State.PAUSED:
			_show_message(MSG_PAUSED)


func _on_run_ended(score: int, is_record: bool, reason: String) -> void:
	var title := "Novo recorde!" if is_record else "Fim da corrida"
	var cause: String = END_REASONS.get(reason, "")
	_show_message(MSG_GAME_OVER % [cause, title, score, SaveManager.high_score])


func _show_message(text: String) -> void:
	_message_label.text = text
	_message_label.visible = true
