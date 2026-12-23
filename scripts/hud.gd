extends CanvasLayer
## Interface: pontos, biscoitos, vidas, ímã, turbo, super giro, recorde, pausa, desafio de ortografia
## e mensagens de início e fim.
## Só lê o GameState e o SaveManager pelos sinais.

const MSG_MENU := "Paçoca Adventure\n\nToque em Jogar ou aperte Espaço para correr\n\nDeslize para os lados: troca de faixa e vira nas curvas\nPara cima: pula · Para baixo: desliza\nCada maçã guarda um super giro: toque para usar!\n\nComplete a palavra: passe pelo portão com a letra certa!"
const MSG_PAUSED := "Pausado\n\nToque em II ou aperte Esc para continuar"
const MSG_GAME_OVER := "%s\n%s\n\nPontos: %d · Recorde: %d\nDistância: %d m%s\n\nToque em Jogar ou aperte Espaço para correr de novo"
const SPEED_LINES_FADE := 0.35 ## segundos para os riscos do turbo aparecerem ou sumirem
const RAIN_FADE := 2.5 ## segundos para a chuva na tela aparecer ou sumir
const MSG_BANK := "Biscoitos guardados: %d"
const MSG_SHIELD := "Escudo: %d"
const MSG_TOAST_WORD := "Nova palavra no álbum: %s"
const MSG_TOAST_PAGE := "Página %s completa! +%d biscoitos"
const MSG_TOAST_SHIELD := "O escudo salvou a Paçoca!"
const MSG_TOAST_SHIELD_GOT := "Pegou um escudo!"
const MSG_TOAST_SHIELD_FULL := "Você já tem %d escudos, o máximo!"
const MSG_TOAST_TURBO := "Largada turbo!"
const MSG_TOAST_SPIN := "Super giro guardado! Toque para usar"
const MSG_SPIN_COUNT := "× %d"
const MSG_LIFE_LOST := "%s\n\nPerdeu uma vida!\n%s\n\nVoltando um pouquinho..."
const MSG_SPACE_ENTER := "Fase secreta!"
const MSG_SPACE_DISTANCE := "%d/%d m"
const MSG_SPACE_FAILED := "%s\n\nDe volta para a cidade..."
const MSG_SPACE_DONE := "Fase secreta completa!"
const MSG_SPACE_PRIZE := "Fase secreta completa!\nVocê ganhou: %s"
## Clarão da ida e da volta do espaço.
const FLASH_COLOR := Color(0.93, 0.85, 1.0)
const FLASH_TIME := 0.7
const MSG_LIVES_LEFT_ONE := "Só falta 1 vida"
const MSG_LIVES_LEFT := "Faltam %d vidas"
const LIVES_TOP := 182.0 ## altura da pílula das vidas (embaixo da de palavras)
const LIVES_RIGHT := 24.0 ## distância da pílula das vidas até a borda direita
const HEART_SIZE := Vector2(34.0, 30.0)
const HEART_FULL := Color("#FF5A7A")
const HEART_EMPTY := Color(1, 1, 1, 0.25)
const SHIELD_TOP := 668.0 ## embaixo das pílulas de ímã, turbo e super giro
const TOAST_TOP := 450.0 ## embaixo do quadro do desafio
const TOAST_TIME := 2.2 ## segundos que o aviso fica na tela
const MENU_BUTTONS_BOTTOM := 150.0 ## distância dos botões do menu até a base da tela
const SHOP_SCENE := preload("res://scenes/Shop.tscn")
const ALBUM_SCENE := preload("res://scenes/Album.tscn")
const OPTIONS_SCENE := preload("res://scenes/Options.tscn")
const CREDITS_SCENE := preload("res://scenes/Credits.tscn")
const SPLASH_SCENE := preload("res://scenes/Splash.tscn")
const MSG_WORDS := "\nPalavras certas: %d · Recorde: %d"
const MSG_WORDS_RECORD := "\nNovo recorde de palavras: %d!"
const MSG_RECORDS := "Recorde: %d · Palavras: %d"
const MSG_DISTANCE := "%d m"
const MSG_WRONG := "Ops! O certo é %s."
const HINT_ASK := "Complete a palavra"
const HINT_SOLVE := "Quanto é?"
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
	"space": "A Paçoca saiu flutuando pelo espaço!",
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
@onready var _spin_pill: PanelContainer = %SpinPill
@onready var _spin_count: Label = %SpinCount
@onready var _speed_lines: ColorRect = %SpeedLines
@onready var _rain: ColorRect = %Rain
@onready var _words_label: Label = %WordsLabel
@onready var _distance_label: Label = %DistanceLabel
@onready var _challenge_panel: PanelContainer = %ChallengePanel
@onready var _challenge_hint: Label = %ChallengeHint
@onready var _challenge_word: Label = %ChallengeWord

var _missed_word := ""
var _hide_tween: Tween
var _lines_tween: Tween
var _rain_tween: Tween
var _toast_tween: Tween
var _menu_box: VBoxContainer
var _bank_label: Label
var _shield_label: Label
var _toast: Label
var _shop: Control
var _album: Control
var _options: Control
var _credits: Control
## Tela de abertura, por cima de tudo; some sozinha depois do toque.
var _splash: Control
var _flash: ColorRect
var _lives_pill: PanelContainer
var _hearts: Array[Control] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.score_changed.connect(_on_score_changed)
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.state_changed.connect(_on_state_changed)
	GameState.run_ended.connect(_on_run_ended)
	GameState.magnet_changed.connect(_on_magnet_changed)
	GameState.boost_changed.connect(_on_boost_changed)
	GameState.spin_charges_changed.connect(_on_spin_charges_changed)
	GameState.spin_charge_added.connect(_show_toast.bind(MSG_TOAST_SPIN))
	(_speed_lines.material as ShaderMaterial).set_shader_parameter(&"intensity", 0.0)
	(_rain.material as ShaderMaterial).set_shader_parameter(&"intensity", 0.0)
	GameState.biome_changed.connect(_on_biome_changed)
	_on_biome_changed(GameState.biome)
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
	_build_menu()
	_build_lives()
	GameState.lives_changed.connect(_on_lives_changed)
	GameState.life_lost.connect(_on_life_lost)
	_on_lives_changed(GameState.lives.left)
	SaveManager.bank_changed.connect(_on_bank_changed)
	SaveManager.shop_changed.connect(_update_shield_label)
	SaveManager.album_word_added.connect(_on_album_word_added)
	GameState.shield_used.connect(_show_toast.bind(MSG_TOAST_SHIELD))
	GameState.shield_collected.connect(_on_shield_collected)
	_build_flash()
	GameState.space_entered.connect(_on_space_entered)
	GameState.space_ended.connect(_on_space_ended)
	GameState.space_left.connect(_on_space_left)
	GameState.space_distance_changed.connect(_on_space_distance_changed)
	SaveManager.accessory_unlocked.connect(_on_accessory_unlocked)
	_on_bank_changed(SaveManager.bank)
	_on_state_changed(GameState.state)
	_splash = SPLASH_SCENE.instantiate()
	add_child(_splash)


func _process(_delta: float) -> void:
	if _magnet_pill.visible:
		_magnet_bar.value = GameState.magnet_time_left / GameState.magnet_duration()
	if _boost_pill.visible:
		_boost_bar.value = GameState.boost_time_left / GameState.boost_duration()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		GameState.toggle_pause()
		get_viewport().set_input_as_handled()


## Botão Voltar do Android: fecha a tela aberta, pausa a corrida ou, se não tem
## mais nada para fechar, sai do jogo.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if is_instance_valid(_splash) and _splash.visible:
		_splash.close()
		return
	for overlay in [_shop, _album, _options, _credits]:
		if overlay.visible:
			overlay.close()
			return
	match GameState.state:
		GameState.State.RUNNING:
			GameState.toggle_pause()
		GameState.State.RESPAWNING:
			pass
		_:
			get_tree().quit()


func _on_score_changed(score: int) -> void:
	_score_label.text = "%d" % score


func _on_coins_changed(coins: int) -> void:
	_coins_label.text = "%d" % coins


func _on_magnet_changed(active: bool) -> void:
	_magnet_pill.visible = active


func _on_spin_charges_changed(charges: int) -> void:
	_spin_pill.visible = charges > 0
	_spin_count.text = MSG_SPIN_COUNT % charges


func _on_boost_changed(active: bool) -> void:
	_boost_pill.visible = active
	if active and is_zero_approx(GameState.run_time):
		_show_toast(MSG_TOAST_TURBO)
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


## Chuva na tela no calçadão com chuva: aparece e some aos poucos.
func _on_biome_changed(biome: int) -> void:
	var rainy := PatternGenerator.is_rainy(biome)
	var rain := _rain.material as ShaderMaterial
	var current := float(rain.get_shader_parameter(&"intensity"))
	if _rain_tween:
		_rain_tween.kill()
	if rainy:
		_rain.visible = true
	elif is_zero_approx(current):
		_rain.visible = false
		return
	_rain_tween = create_tween()
	_rain_tween.tween_method(func(v: float) -> void: rain.set_shader_parameter(&"intensity", v),
		current, 1.0 if rainy else 0.0, RAIN_FADE)
	if not rainy:
		_rain_tween.tween_callback(_rain.hide)


func _on_challenge_shown(challenge: WordBank.Challenge) -> void:
	_show_challenge(HINT_ASK if challenge.is_word() else HINT_SOLVE, COLOR_HINT, challenge.display(), COLOR_WORD)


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
	var in_menu := state == GameState.State.MENU or state == GameState.State.GAME_OVER
	_menu_box.visible = in_menu
	_update_shield_label()
	if not in_menu:
		_shop.hide()
		_album.hide()
		_options.hide()
		_credits.hide()
	_pause_button.visible = state == GameState.State.RUNNING or state == GameState.State.PAUSED
	_lives_pill.visible = not in_menu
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


func _on_life_lost(reason: String, lives_left: int) -> void:
	var cause: String = END_REASONS.get(reason, "")
	if reason == "wrong" and not _missed_word.is_empty():
		cause = MSG_WRONG % _missed_word
	_challenge_panel.hide()
	var left := MSG_LIVES_LEFT_ONE if lives_left == 1 else MSG_LIVES_LEFT % lives_left
	_show_message(MSG_LIFE_LOST % [cause, left])
	_lives_pill.pivot_offset = _lives_pill.size / 2.0
	_lives_pill.scale = Vector2.ONE * 1.3
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_lives_pill, "scale", Vector2.ONE, POP_TIME * 2.0)


## Entrou no portal: clarão e, se havia uma palavra na tela, ela espera a volta.
func _on_space_entered() -> void:
	_flash_screen()
	_challenge_panel.hide()
	_show_toast(MSG_SPACE_ENTER)


func _on_space_ended(completed: bool, reason: String) -> void:
	if completed:
		_show_toast(MSG_SPACE_DONE)
	else:
		var cause: String = END_REASONS.get(reason, "")
		if reason == "wrong" and not _missed_word.is_empty():
			cause = MSG_WRONG % _missed_word
		_challenge_panel.hide()
		_show_message(MSG_SPACE_FAILED % cause)


func _on_space_left() -> void:
	_flash_screen()
	_message_panel.visible = false
	_challenge_panel.hide()
	if GameState.challenge != null:
		_on_challenge_shown(GameState.challenge)


func _on_space_distance_changed(meters: int) -> void:
	_distance_label.text = MSG_SPACE_DISTANCE % [meters, int(SpacePath.LENGTH)]


func _on_accessory_unlocked(id: StringName) -> void:
	_show_toast(MSG_SPACE_PRIZE % ShopCatalog.title(id))


func _build_flash() -> void:
	_flash = ColorRect.new()
	_flash.color = FLASH_COLOR
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.hide()
	add_child(_flash)
	move_child(_flash, 0) # por baixo dos números e avisos


func _flash_screen() -> void:
	_flash.modulate.a = 1.0
	_flash.show()
	var tween := create_tween()
	tween.tween_property(_flash, "modulate:a", 0.0, FLASH_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(_flash.hide)


func _on_lives_changed(lives: int) -> void:
	for i in _hearts.size():
		_hearts[i].set_meta(&"full", i < lives)
		_hearts[i].queue_redraw()


## Pílula com um coração por vida, embaixo da pílula de palavras.
func _build_lives() -> void:
	_lives_pill = PanelContainer.new()
	_lives_pill.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.NAVY, 40, 10.0))
	_lives_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lives_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_lives_pill.offset_top = LIVES_TOP
	_lives_pill.offset_right = -LIVES_RIGHT
	_lives_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lives_pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_lives_pill.add_child(row)
	for i in Lives.MAX_LIVES:
		var heart := Control.new()
		heart.custom_minimum_size = HEART_SIZE
		heart.set_meta(&"full", true)
		heart.draw.connect(_draw_heart.bind(heart))
		row.add_child(heart)
		_hearts.append(heart)


## Coração desenhado com dois círculos e um triângulo: cheio = vida que sobra.
func _draw_heart(heart: Control) -> void:
	var color := HEART_FULL if heart.get_meta(&"full", true) else HEART_EMPTY
	var w := heart.size.x
	var h := heart.size.y
	var radius := w * 0.26
	heart.draw_circle(Vector2(w * 0.29, h * 0.33), radius, color)
	heart.draw_circle(Vector2(w * 0.71, h * 0.33), radius, color)
	heart.draw_colored_polygon(PackedVector2Array([
		Vector2(w * 0.05, h * 0.42), Vector2(w * 0.5, h * 0.36), Vector2(w * 0.95, h * 0.42), Vector2(w * 0.5, h * 0.95),
	]), color)


func _show_message(text: String) -> void:
	_message_label.text = text
	_message_panel.visible = true


## Botões do menu e do fim da corrida (Loja, Jogar, Álbum, Opções, Créditos), biscoitos
## guardados, contador de escudos, aviso rápido, e as telas da loja, do álbum, das opções
## e dos créditos.
func _build_menu() -> void:
	_menu_box = VBoxContainer.new()
	_menu_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_menu_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_menu_box.offset_bottom = -MENU_BUTTONS_BOTTOM
	_menu_box.add_theme_constant_override("separation", 14)
	add_child(_menu_box)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_menu_box.add_child(row)
	var shop_button := UiStyle.button("Loja", 32, UiStyle.GREEN, UiStyle.GREEN_DARK)
	var play_button := UiStyle.button("Jogar", 44)
	var album_button := UiStyle.button("Álbum", 32, UiStyle.GREEN, UiStyle.GREEN_DARK)
	for button in [shop_button, play_button, album_button]:
		row.add_child(button)
	play_button.pressed.connect(_on_play_pressed)
	_bank_label = UiStyle.label("", 26, true)
	_bank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bank_label.add_theme_color_override("font_outline_color", UiStyle.NAVY)
	_bank_label.add_theme_constant_override("outline_size", 10)
	_menu_box.add_child(_bank_label)
	# Opções e Créditos lado a lado, menores que os botões principais
	var small_row := HBoxContainer.new()
	small_row.alignment = BoxContainer.ALIGNMENT_CENTER
	small_row.add_theme_constant_override("separation", 16)
	_menu_box.add_child(small_row)
	var options_button := UiStyle.button("Opções", 26, UiStyle.NAVY_SOLID, UiStyle.NAVY_SOLID.darkened(0.3))
	var credits_button := UiStyle.button("Créditos", 26, UiStyle.NAVY_SOLID, UiStyle.NAVY_SOLID.darkened(0.3))
	small_row.add_child(options_button)
	small_row.add_child(credits_button)

	_shield_label = UiStyle.label("", 22, true)
	_shield_label.add_theme_color_override("font_outline_color", UiStyle.NAVY)
	_shield_label.add_theme_constant_override("outline_size", 8)
	_shield_label.position = Vector2(24.0, SHIELD_TOP)
	add_child(_shield_label)

	_toast = UiStyle.label("", 28, true, UiStyle.TEXT_SOFT)
	_toast.add_theme_color_override("font_outline_color", UiStyle.NAVY)
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_top = TOAST_TOP
	_toast.hide()
	add_child(_toast)

	_shop = SHOP_SCENE.instantiate()
	add_child(_shop)
	_album = ALBUM_SCENE.instantiate()
	add_child(_album)
	shop_button.pressed.connect(_open_overlay.bind(_shop))
	album_button.pressed.connect(_open_overlay.bind(_album))
	_options = OPTIONS_SCENE.instantiate()
	add_child(_options)
	options_button.pressed.connect(_open_overlay.bind(_options))
	_credits = CREDITS_SCENE.instantiate()
	add_child(_credits)
	credits_button.pressed.connect(_open_overlay.bind(_credits))


func _open_overlay(overlay: Control) -> void:
	AudioManager.play(&"tap")
	overlay.open()


func _on_play_pressed() -> void:
	AudioManager.play(&"tap")
	if GameState.state == GameState.State.GAME_OVER:
		GameState.restart()
	else:
		GameState.start_run()


func _on_bank_changed(bank: int) -> void:
	_bank_label.text = MSG_BANK % bank


func _update_shield_label() -> void:
	var count := SaveManager.item_count(ShopCatalog.SHIELD_ITEM)
	_shield_label.text = MSG_SHIELD % count
	_shield_label.visible = count > 0 and GameState.state == GameState.State.RUNNING


func _on_shield_collected(stored: bool) -> void:
	_show_toast(MSG_TOAST_SHIELD_GOT if stored else MSG_TOAST_SHIELD_FULL % ShopCatalog.MAX_ITEM_STOCK)


func _on_album_word_added(word: String, rule: String, page_complete: bool) -> void:
	if page_complete:
		_show_toast(MSG_TOAST_PAGE % [rule.to_upper(), SaveManager.ALBUM_PAGE_REWARD])
	else:
		_show_toast(MSG_TOAST_WORD % word)


func _show_toast(text: String) -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast.text = text
	_toast.modulate.a = 1.0
	_toast.show()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_TIME)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, POP_TIME)
	_toast_tween.tween_callback(_toast.hide)
