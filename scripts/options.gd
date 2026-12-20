extends Control
## Opções: volume e mudo da música, da dica falada e dos sons do jogo, e o
## botão de apagar o progresso (recordes, biscoitos, compras e álbum), que
## pede confirmação antes.

signal closed

const CHANNELS: Array[Dictionary] = [
	{"channel": SaveManager.Channel.MUSIC, "name": "Música"},
	{"channel": SaveManager.Channel.VOICE, "name": "Dica falada"},
	{"channel": SaveManager.Channel.SFX, "name": "Sons do jogo"},
]
const MSG_ON := "Ligado"
const MSG_MUTED := "Mudo"
const MSG_PERCENT := "%d%%"
const MSG_RESET_INFO := "Apaga recordes, biscoitos guardados, melhorias, itens, adereços e o álbum de palavras. As opções de som ficam."
const MSG_RESET_ASK := "Apagar todo o progresso?\nIsso não tem volta."
const MSG_RESET_DONE := "Progresso apagado. Boa corrida nova!"
const PERCENT_WIDTH := 76.0
const MUTE_WIDTH := 150.0

## Controles de cada canal, na ordem de CHANNELS.
var _sliders: Array[HSlider] = []
var _percents: Array[Label] = []
var _mute_buttons: Array[Button] = []
var _reset_button: Button
var _confirm_box: VBoxContainer
var _reset_label: Label


func _ready() -> void:
	var column := UiStyle.overlay(self)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := UiStyle.label("Opções", 44, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := UiStyle.button("Voltar", 28)
	back.pressed.connect(close)
	header.add_child(back)

	column.add_child(UiStyle.label("Som", 32, true, UiStyle.TEXT_SOFT))
	for i in CHANNELS.size():
		column.add_child(_make_channel_row(i))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 20.0)
	column.add_child(spacer)
	column.add_child(UiStyle.label("Progresso", 32, true, UiStyle.TEXT_SOFT))
	_reset_label = UiStyle.label(MSG_RESET_INFO, 22, false, UiStyle.TEXT_DIM)
	_reset_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_reset_label)
	_reset_button = UiStyle.button("Apagar progresso", 28, UiStyle.RED, UiStyle.RED_DARK)
	_reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_reset_button.pressed.connect(_on_reset_pressed)
	column.add_child(_reset_button)

	# confirmação: só apaga com o segundo toque, no botão vermelho
	_confirm_box = VBoxContainer.new()
	_confirm_box.add_theme_constant_override("separation", 12)
	column.add_child(_confirm_box)
	var ask := UiStyle.label(MSG_RESET_ASK, 26, true)
	_confirm_box.add_child(ask)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	_confirm_box.add_child(buttons)
	var confirm := UiStyle.button("Apagar tudo", 28, UiStyle.RED, UiStyle.RED_DARK)
	confirm.pressed.connect(_on_reset_confirmed)
	buttons.add_child(confirm)
	var cancel := UiStyle.button("Cancelar", 28, UiStyle.GREEN, UiStyle.GREEN_DARK)
	cancel.pressed.connect(_on_reset_cancelled)
	buttons.add_child(cancel)
	hide()


func _make_channel_row(index: int) -> Control:
	var channel: SaveManager.Channel = CHANNELS[index].channel
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CARD, 20, 14.0))
	# em cima: nome e botão de mudo; embaixo: a barra larga, boa para o dedo
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	card.add_child(lines)
	var top := HBoxContainer.new()
	lines.add_child(top)
	var name_label := UiStyle.label(CHANNELS[index].name, 28, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var mute := UiStyle.button("", 24, UiStyle.GREEN, UiStyle.GREEN_DARK)
	mute.custom_minimum_size = Vector2(MUTE_WIDTH, 0.0)
	mute.pressed.connect(_on_mute_pressed.bind(channel, index))
	top.add_child(mute)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	lines.add_child(bottom)
	var slider := UiStyle.slider()
	slider.value_changed.connect(_on_volume_changed.bind(channel, index))
	slider.drag_ended.connect(_on_volume_released.bind(channel))
	bottom.add_child(slider)
	var percent := UiStyle.label("", 24, true, UiStyle.TEXT_SOFT)
	percent.custom_minimum_size = Vector2(PERCENT_WIDTH, 0.0)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(percent)
	_sliders.append(slider)
	_percents.append(percent)
	_mute_buttons.append(mute)
	return card


func open() -> void:
	_refresh()
	_confirm_box.hide()
	_reset_button.show()
	_reset_label.text = MSG_RESET_INFO
	show()
	GameState.set_menu_overlay(true)


func close() -> void:
	hide()
	GameState.set_menu_overlay(false)
	AudioManager.play(&"tap")
	closed.emit()


func _refresh() -> void:
	for i in CHANNELS.size():
		var channel: SaveManager.Channel = CHANNELS[i].channel
		_sliders[i].set_value_no_signal(roundf(SaveManager.volume(channel) * 100.0))
		_update_row(i, channel)


func _update_row(index: int, channel: SaveManager.Channel) -> void:
	var muted := SaveManager.is_muted(channel)
	_percents[index].text = MSG_PERCENT % int(_sliders[index].value)
	_mute_buttons[index].text = MSG_MUTED if muted else MSG_ON
	var color := UiStyle.DISABLED if muted else UiStyle.GREEN
	var style := _mute_buttons[index].get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	style.bg_color = color
	style.border_color = color.darkened(0.3)
	_mute_buttons[index].add_theme_stylebox_override("normal", style)
	_mute_buttons[index].add_theme_stylebox_override("hover", style)
	_sliders[index].modulate.a = 0.45 if muted else 1.0


func _on_volume_changed(value: float, channel: SaveManager.Channel, index: int) -> void:
	SaveManager.set_volume(channel, value / 100.0)
	# mexer no volume tira o mudo, para dar para ouvir o ajuste
	if SaveManager.is_muted(channel) and value > 0.0:
		SaveManager.set_muted(channel, false)
	_update_row(index, channel)


## Soltou a barra: toca uma amostra do canal no volume novo.
func _on_volume_released(_changed: bool, channel: SaveManager.Channel) -> void:
	match channel:
		SaveManager.Channel.SFX:
			AudioManager.play(&"coin")
		SaveManager.Channel.VOICE:
			AudioManager.speak("paçoca")


func _on_mute_pressed(channel: SaveManager.Channel, index: int) -> void:
	SaveManager.set_muted(channel, not SaveManager.is_muted(channel))
	AudioManager.play(&"tap")
	_update_row(index, channel)


func _on_reset_pressed() -> void:
	AudioManager.play(&"tap")
	_reset_button.hide()
	_confirm_box.show()


func _on_reset_cancelled() -> void:
	AudioManager.play(&"tap")
	_confirm_box.hide()
	_reset_button.show()


func _on_reset_confirmed() -> void:
	SaveManager.reset_progress()
	AudioManager.play(&"wrong")
	_confirm_box.hide()
	_reset_button.show()
	_reset_label.text = MSG_RESET_DONE
