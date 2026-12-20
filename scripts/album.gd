extends Control
## Álbum de palavras: cada palavra acertada nos desafios entra na página da
## sua grafia (s, ss, ç, z, g, j, r, rr). Página completa dá biscoitos.
## Também liga e desliga a dica falada.

signal closed

const MSG_TOTAL := "%d de %d palavras"
const MSG_PAGE := "%s  ·  %d/%d"
const MSG_REWARD := "Complete uma página e ganhe %d biscoitos"
const MSG_PAGE_DONE := "Página completa!"
const MSG_VOICE_ON := "Dica falada: ligada"
const MSG_VOICE_OFF := "Dica falada: desligada"
const HIDDEN_LETTER := "?"
const COLOR_KNOWN := Color("#7BE08F")
const COLOR_PAGE_DONE := Color("#FFD24A")

var _total_label: Label
var _voice_button: Button
var _list: VBoxContainer


func _ready() -> void:
	var column := UiStyle.overlay(self)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := UiStyle.label("Álbum de palavras", 44, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := UiStyle.button("Voltar", 28)
	back.pressed.connect(close)
	header.add_child(back)
	_total_label = UiStyle.label("", 28, true, UiStyle.TEXT_SOFT)
	column.add_child(_total_label)
	column.add_child(UiStyle.label(MSG_REWARD % SaveManager.ALBUM_PAGE_REWARD, 20, false, UiStyle.TEXT_DIM))
	_voice_button = UiStyle.button("", 24, UiStyle.GREEN, UiStyle.GREEN_DARK)
	_voice_button.pressed.connect(_on_voice_pressed)
	column.add_child(_voice_button)
	_list = UiStyle.scroll(column)
	hide()


func open() -> void:
	_refresh()
	show()
	GameState.set_menu_overlay(true)


func close() -> void:
	hide()
	GameState.set_menu_overlay(false)
	AudioManager.play(&"tap")
	closed.emit()


func _on_voice_pressed() -> void:
	AudioManager.play(&"tap")
	SaveManager.set_voice_hint(not SaveManager.voice_hint)
	_update_voice_button()


func _update_voice_button() -> void:
	_voice_button.text = MSG_VOICE_ON if SaveManager.voice_hint else MSG_VOICE_OFF


func _refresh() -> void:
	_update_voice_button()
	for child in _list.get_children():
		child.queue_free()
	var total := 0
	for rule in WordBank.ALBUM_RULES:
		total += WordBank.album_words(rule).size()
		_list.add_child(_make_page(rule))
	_total_label.text = MSG_TOTAL % [SaveManager.album.size(), total]


func _make_page(rule: String) -> Control:
	var words := WordBank.album_words(rule)
	var known := SaveManager.album_page_count(rule)
	var complete := known == words.size()
	var card := PanelContainer.new()
	var style := UiStyle.box(UiStyle.CARD, 20, 14.0)
	if complete:
		style.border_color = COLOR_PAGE_DONE
		style.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	card.add_child(column)
	var heading := MSG_PAGE % [rule.to_upper(), known, words.size()]
	if complete:
		heading += "  ·  " + MSG_PAGE_DONE
	column.add_child(UiStyle.label(heading, 30, true, COLOR_PAGE_DONE if complete else UiStyle.TEXT))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 8)
	column.add_child(flow)
	for word in words:
		var learned := word in SaveManager.album
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UiStyle.box(Color(1, 1, 1, 0.14 if learned else 0.06), 14, 8.0))
		var text := word if learned else HIDDEN_LETTER.repeat(word.length())
		chip.add_child(UiStyle.label(text, 24, true, COLOR_KNOWN if learned else UiStyle.TEXT_DIM))
		flow.add_child(chip)
	return card
