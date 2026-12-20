class_name UiStyle
extends RefCounted
## Peças de interface montadas por código (loja, álbum, opções, botões do menu),
## no estilo do HUD: pílulas azul-marinho a 75%, botões laranja, Baloo 2 e Nunito.

const FONT_TITLE := preload("res://assets/fonts/baloo2_extrabold.tres")
const FONT_BODY := preload("res://assets/fonts/nunito_bold.tres")
const NAVY := Color(0.118, 0.227, 0.4, 0.75)
const NAVY_SOLID := Color(0.118, 0.227, 0.4, 0.98)
const CARD := Color(1, 1, 1, 0.1)
const ORANGE := Color(1, 0.624, 0.11)
const ORANGE_DARK := Color(0.8, 0.42, 0.05)
const GREEN := Color("#5DBB63")
const GREEN_DARK := Color("#3E8E44")
const DISABLED := Color(0.55, 0.58, 0.65)
const RED := Color("#E0533D")
const RED_DARK := Color("#A83525")
const TEXT := Color(1, 1, 1)
const TEXT_SOFT := Color(1, 0.851, 0.6)
const TEXT_DIM := Color(1, 1, 1, 0.55)


static func box(color: Color, radius: int = 24, margin: float = 16.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	style.set_content_margin_all(margin)
	return style


static func label(text: String, size: int, title_font: bool = false, color: Color = TEXT) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", FONT_TITLE if title_font else FONT_BODY)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node


## Botão arredondado com degrau embaixo (laranja por padrão).
static func button(text: String, size: int = 30, color: Color = ORANGE, border: Color = ORANGE_DARK) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_override("font", FONT_TITLE)
	node.add_theme_font_size_override("font_size", size)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_disabled_color"]:
		node.add_theme_color_override(state, TEXT)
	var normal := box(color, 40, 12.0)
	normal.content_margin_left = 26.0
	normal.content_margin_right = 26.0
	normal.border_width_bottom = 6
	normal.border_color = border
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.border_width_bottom = 0
	pressed.border_width_top = 4
	pressed.bg_color = color.darkened(0.08)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = DISABLED
	disabled.border_color = DISABLED.darkened(0.3)
	node.add_theme_stylebox_override("normal", normal)
	node.add_theme_stylebox_override("hover", normal)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("disabled", disabled)
	return node


## Tela cheia escurecida com um painel no meio (loja e álbum).
static func overlay(parent: Control) -> VBoxContainer:
	parent.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.1, 0.2, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(NAVY_SOLID, 32, 26.0))
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 28.0
	panel.offset_right = -28.0
	panel.offset_top = 60.0
	panel.offset_bottom = -60.0
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	return column


## Rolagem vertical que ocupa o espaço que sobrar na coluna.
static func scroll(column: VBoxContainer) -> VBoxContainer:
	var scroller := ScrollContainer.new()
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroller)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroller.add_child(list)
	return list


## Barra deslizante de volume (0 a 100), grossa para o dedo.
static func slider() -> HSlider:
	var node := HSlider.new()
	node.min_value = 0.0
	node.max_value = 100.0
	node.step = 1.0
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2(0.0, 48.0)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := box(Color(1, 1, 1, 0.18), 10, 0.0)
	track.content_margin_top = 7.0
	track.content_margin_bottom = 7.0
	var filled := box(ORANGE, 10, 0.0)
	filled.content_margin_top = 7.0
	filled.content_margin_bottom = 7.0
	node.add_theme_stylebox_override("slider", track)
	node.add_theme_stylebox_override("grabber_area", filled)
	node.add_theme_stylebox_override("grabber_area_highlight", filled)
	return node


## Barra de progresso arredondada (0 a 1), com a cor do preenchimento.
static func progress(fraction: float, fill: Color = ORANGE, height: float = 14.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(fraction, 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", box(Color(1, 1, 1, 0.16), int(height / 2.0), 0.0))
	bar.add_theme_stylebox_override("fill", box(fill, int(height / 2.0), 0.0))
	return bar


## Etiqueta em pílula (fundo colorido, texto pequeno em negrito).
static func pill(text: String, size: int, color: Color, text_color: Color = TEXT) -> PanelContainer:
	var node := PanelContainer.new()
	var style := box(color, 40, 4.0)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	node.add_theme_stylebox_override("panel", style)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(label(text, size, true, text_color))
	return node


## Botão de aba: laranja quando escolhida, translúcido quando não.
static func tab(text: String, selected: bool) -> Button:
	var node := button(text, 26) if selected else button(text, 26, Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.06))
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node
