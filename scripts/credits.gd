extends Control
## Créditos: quem criou o jogo e, embaixo, o que veio de terceiros (mesma
## lista do CREDITS.md).

signal closed

## Criadores do jogo, na ordem em que aparecem.
const CREATORS: Array[Dictionary] = [
	{"name": "Caego", "role": "Desenvolvimento, direção e produção"},
	{"name": "Caio", "role": "Ideia e direção criativa"},
	{"name": "Paçoca", "role": "Inspiração e estrela"},
]
## Assets de terceiros (manter igual ao CREDITS.md).
const THIRD_PARTY: Array[Dictionary] = [
	{"name": "Godot Engine", "info": "Godot Foundation e colaboradores · MIT"},
	{"name": "Fonte Baloo 2", "info": "The Baloo 2 Project Authors (Ek Type) · SIL OFL 1.1"},
	{"name": "Fonte Nunito", "info": "The Nunito Project Authors · SIL OFL 1.1"},
]
const MSG_TITLE := "Créditos"
const MSG_CREATORS := "Criadores"
const MSG_THIRD_PARTY := "Feito com"
const MSG_THANKS := "Obrigado por correr com a Paçoca!"
const SECTION_GAP := 20.0


func _ready() -> void:
	var column := UiStyle.overlay(self)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := UiStyle.label(MSG_TITLE, 44, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := UiStyle.button("Voltar", 28)
	back.pressed.connect(close)
	header.add_child(back)

	var list := UiStyle.scroll(column)
	list.add_child(UiStyle.label(MSG_CREATORS, 32, true, UiStyle.TEXT_SOFT))
	for creator in CREATORS:
		list.add_child(_make_card(creator.name, creator.role, 32))

	list.add_child(_gap())
	list.add_child(UiStyle.label(MSG_THIRD_PARTY, 32, true, UiStyle.TEXT_SOFT))
	for item in THIRD_PARTY:
		list.add_child(_make_card(item.name, item.info, 26))

	list.add_child(_gap())
	var thanks := UiStyle.label(MSG_THANKS, 26, true)
	thanks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thanks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(thanks)
	hide()


## Cartão com o nome em destaque e a função (ou origem e licença) embaixo.
func _make_card(title: String, subtitle: String, title_size: int) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CARD, 20, 14.0))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	card.add_child(lines)
	lines.add_child(UiStyle.label(title, title_size, true))
	var sub := UiStyle.label(subtitle, 22, false, UiStyle.TEXT_DIM)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(sub)
	return card


func _gap() -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, SECTION_GAP)
	return spacer


func open() -> void:
	show()
	GameState.set_menu_overlay(true)


func close() -> void:
	hide()
	GameState.set_menu_overlay(false)
	AudioManager.play(&"tap")
	closed.emit()
