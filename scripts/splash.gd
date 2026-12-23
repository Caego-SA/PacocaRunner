extends Control
## Tela de abertura (o Hud a põe por cima de tudo; o botão Voltar do Android também
## a fecha, pelo Hud): a arte do jogo em tela cheia (a mesma da tela de carregamento,
## `application/boot_splash/image`) com "Toque para começar". Aparece só uma vez,
## quando o jogo abre; com um toque (ou qualquer tecla) some e mostra o menu.

const ART := preload("res://assets/textures/abertura.png")
const MSG_TAP := "Toque para começar"
## Altura do aviso, medida de baixo para cima.
const TAP_BOTTOM := 120.0
## Tempo de um ciclo do aviso piscando devagar.
const PULSE_TIME := 1.6
## Tempo do sumiço da tela depois do toque.
const FADE_TIME := 0.35

## Já passou da abertura nesta vez que o jogo abriu (a cena recarrega a cada vida).
static var seen := false

var _closing := false


func _ready() -> void:
	if seen:
		queue_free()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var art := TextureRect.new()
	art.texture = ART
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(art)

	var tap := UiStyle.label(MSG_TAP, 36, true)
	tap.add_theme_color_override("font_outline_color", UiStyle.NAVY_SOLID)
	tap.add_theme_constant_override("outline_size", 14)
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tap.offset_bottom = -TAP_BOTTOM
	add_child(tap)
	var pulse := tap.create_tween().set_loops()
	pulse.tween_property(tap, "modulate:a", 0.35, PULSE_TIME / 2.0).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(tap, "modulate:a", 1.0, PULSE_TIME / 2.0).set_trans(Tween.TRANS_SINE)

	GameState.set_menu_overlay(true)
	GameState.state_changed.connect(_on_state_changed)


func _input(event: InputEvent) -> void:
	var pressed := event.is_pressed() and not event.is_echo()
	if not pressed or not (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch):
		return
	get_viewport().set_input_as_handled()
	close()


func close() -> void:
	if _closing:
		return
	_closing = true
	seen = true
	GameState.set_menu_overlay(false)
	AudioManager.play(&"tap")
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	fade.tween_callback(queue_free)


## A corrida começou por outro caminho (como nos testes): some na hora.
func _on_state_changed(state: GameState.State) -> void:
	if state != GameState.State.MENU and not _closing:
		_closing = true
		seen = true
		queue_free()
