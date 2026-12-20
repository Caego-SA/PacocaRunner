extends Control
## Álbum de palavras: cada palavra acertada nos desafios entra na página da
## sua grafia (s, ss, ç, z, g, j, r, rr, x, ch). Página completa dá biscoitos.
## (A dica falada liga e desliga nas Opções.)

signal closed

const MSG_TOTAL := "%d de %d palavras"
const MSG_PAGES := "%d de %d páginas completas"
const MSG_PAGE := "Página do %s"
const MSG_PAGE_COUNT := "%d de %d"
const MSG_REWARD := "Complete uma página e ganhe %d biscoitos"
const MSG_PAGE_DONE := "Ganhou!"
const HIDDEN_LETTER := "•"
const COLOR_PAGE_DONE := Color("#FFD24A")
const CHIP_KNOWN := Color("#FFF4DC") ## placa clara, como a dos portões
const CHIP_KNOWN_TEXT := Color("#1E3A66")
const CHIP_HIDDEN := Color(1, 1, 1, 0.07)
## Cor de cada página (a grafia aparece nessa cor dentro das palavras).
const PAGE_COLORS := {
	"s": Color("#E0533D"), "ss": Color("#D93F7E"), "ç": Color("#9C5BD0"), "z": Color("#3F7FD9"),
	"g": Color("#2F9E8F"), "j": Color("#4E9E3A"), "r": Color("#E08A1C"), "rr": Color("#C0492B"),
	"x": Color("#D4A017"), "ch": Color("#9A6B43"),
}
const BADGE_SIZE := 72.0
const REWARD_ICON_SIZE := 30.0
const CHIP_FONT := 24

var _total_label: Label
var _total_bar: ProgressBar
var _pages_label: Label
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
	# resumo: palavras, barra e páginas completas
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0.22), 22, 14.0))
	column.add_child(summary)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	summary.add_child(lines)
	_total_label = UiStyle.label("", 30, true, UiStyle.TEXT_SOFT)
	lines.add_child(_total_label)
	_total_bar = UiStyle.progress(0.0, COLOR_PAGE_DONE, 16.0)
	lines.add_child(_total_bar)
	var foot := HBoxContainer.new()
	lines.add_child(foot)
	_pages_label = UiStyle.label("", 20, false, UiStyle.TEXT)
	_pages_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_pages_label)
	lines.add_child(UiStyle.label(MSG_REWARD % SaveManager.ALBUM_PAGE_REWARD, 18, false, UiStyle.TEXT_DIM))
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


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var total := 0
	var complete_pages := 0
	for rule in WordBank.ALBUM_RULES:
		var size := WordBank.album_words(rule).size()
		total += size
		if SaveManager.album_page_count(rule) == size:
			complete_pages += 1
		_list.add_child(_make_page(rule))
	var known := SaveManager.album.size()
	_total_label.text = MSG_TOTAL % [known, total]
	_total_bar.value = float(known) / maxf(1.0, float(total))
	_pages_label.text = MSG_PAGES % [complete_pages, WordBank.ALBUM_RULES.size()]


## Página de uma grafia: selo com a grafia, progresso, prêmio e as palavras.
func _make_page(rule: String) -> Control:
	var words := WordBank.album_words(rule)
	var known := SaveManager.album_page_count(rule)
	var complete := known == words.size()
	var color: Color = PAGE_COLORS.get(rule, UiStyle.ORANGE)
	var card := PanelContainer.new()
	var style := UiStyle.box(UiStyle.CARD, 22, 14.0)
	if complete:
		style.border_color = COLOR_PAGE_DONE
		style.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	column.add_child(top)
	top.add_child(_badge(rule, color))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	top.add_child(info)
	var heading := HBoxContainer.new()
	info.add_child(heading)
	var name_label := UiStyle.label(MSG_PAGE % rule.to_upper(), 28, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(name_label)
	heading.add_child(UiStyle.label(MSG_PAGE_COUNT % [known, words.size()], 22, true, COLOR_PAGE_DONE if complete else UiStyle.TEXT_SOFT))
	info.add_child(UiStyle.progress(float(known) / float(words.size()), COLOR_PAGE_DONE if complete else color, 12.0))
	var reward := _reward(complete)
	reward.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(reward)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	column.add_child(flow)
	for word in words:
		flow.add_child(_chip(word, rule, color, word in SaveManager.album))
	return card


## Selo redondo com a grafia da página.
func _badge(rule: String, color: Color) -> Control:
	var badge := PanelContainer.new()
	var style := UiStyle.box(color, int(BADGE_SIZE / 2.0), 0.0)
	style.border_width_bottom = 5
	style.border_color = color.darkened(0.3)
	badge.add_theme_stylebox_override("panel", style)
	badge.custom_minimum_size = Vector2(BADGE_SIZE, BADGE_SIZE)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var letter := UiStyle.label(rule.to_upper(), 34, true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(letter)
	return badge


## Prêmio da página: biscoitos a ganhar, ou "Ganhou!" quando completa.
func _reward(complete: bool) -> Control:
	if complete:
		return UiStyle.pill(MSG_PAGE_DONE, 20, UiStyle.GREEN)
	var pill := PanelContainer.new()
	var style := UiStyle.box(Color(0, 0, 0, 0.25), 40, 2.0)
	style.content_margin_left = 6.0
	style.content_margin_right = 14.0
	pill.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	pill.add_child(row)
	var coin := ShopPreview.build(ShopCatalog.COIN_UPGRADE, REWARD_ICON_SIZE)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	row.add_child(UiStyle.label("+%d" % SaveManager.ALBUM_PAGE_REWARD, 20, true, UiStyle.TEXT_SOFT))
	return pill


## Palavra do álbum: aprendida na placa clara com a grafia colorida; a que
## falta mostra só a grafia, com pontinhos no lugar das outras letras.
func _chip(word: String, rule: String, color: Color, learned: bool) -> Control:
	var chip := PanelContainer.new()
	var style := UiStyle.box(CHIP_KNOWN if learned else CHIP_HIDDEN, 14, 6.0)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	if learned:
		style.border_width_bottom = 3
		style.border_color = CHIP_KNOWN.darkened(0.2)
	chip.add_theme_stylebox_override("panel", style)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_override("normal_font", UiStyle.FONT_TITLE)
	text.add_theme_font_size_override("normal_font_size", CHIP_FONT)
	var gap := WordBank.album_gap(word)
	var head := word.substr(0, gap)
	var tail := word.substr(gap + rule.length())
	var letters := word.substr(gap, rule.length())
	if learned:
		text.add_theme_color_override("default_color", CHIP_KNOWN_TEXT)
		text.text = "%s[color=#%s]%s[/color]%s" % [head, color.to_html(false), letters, tail]
	else:
		text.add_theme_color_override("default_color", UiStyle.TEXT_DIM)
		text.text = "%s[color=#%s]%s[/color]%s" % [HIDDEN_LETTER.repeat(head.length()), color.lightened(0.35).to_html(false), letters, HIDDEN_LETTER.repeat(tail.length())]
	chip.add_child(text)
	return chip
