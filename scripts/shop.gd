extends Control
## Loja: gasta os biscoitos guardados em melhorias, itens e adereços.
## Lê e compra pelo SaveManager; os preços vêm do ShopCatalog.

signal closed

const TABS := [
	[ShopCatalog.Kind.UPGRADE, "Melhorias"],
	[ShopCatalog.Kind.ITEM, "Itens"],
	[ShopCatalog.Kind.ACCESSORY, "Adereços"],
]
const TAB_HINTS := {
	ShopCatalog.Kind.UPGRADE: "Valem para sempre, a cada corrida.",
	ShopCatalog.Kind.ITEM: "Cada um é gasto uma vez. Guarde até %d.",
	ShopCatalog.Kind.ACCESSORY: "Compre uma vez e troque quando quiser.",
}
const MSG_LEVEL := "Nível %d de %d"
const MSG_STOCK := "Você tem %d"
const MSG_WEARING := "Usando"
## Adereço secreto ainda não ganho: aparece sem nome, com uma pista.
const MSG_SECRET_TITLE := "???"
const MSG_SECRET_HINT := "Dizem que uma caçamba do centro esconde um segredo..."
const MSG_SECRET_BUTTON := "Secreto"
const ICON_SIZE := 104.0
const ACCESSORY_ICON_SIZE := 150.0
const COIN_ICON_SIZE := 40.0
const BANK_ICON_SIZE := 44.0
const PRICE_BUTTON_SIZE := Vector2(136.0, 64.0)
const LEVEL_BAR_HEIGHT := 12.0
const ACCESSORY_COLUMNS := 2
const ICON_BACK := Color(1, 1, 1, 0.12)
const CARD_EQUIPPED := Color("#5DBB63")

var _bank_label: Label
var _tabs: HBoxContainer
var _hint: Label
var _list: VBoxContainer
var _kind: int = ShopCatalog.Kind.UPGRADE


func _ready() -> void:
	var column := UiStyle.overlay(self)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title := UiStyle.label("Loja", 56, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var bank := PanelContainer.new()
	bank.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0.25), 40, 6.0))
	bank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(bank)
	var bank_row := HBoxContainer.new()
	bank_row.add_theme_constant_override("separation", 6)
	bank.add_child(bank_row)
	bank_row.add_child(ShopPreview.build(ShopCatalog.COIN_UPGRADE, BANK_ICON_SIZE))
	_bank_label = UiStyle.label("", 32, true, UiStyle.TEXT_SOFT)
	bank_row.add_child(_bank_label)
	bank_row.add_child(Control.new())  # folga à direita do número
	var back := UiStyle.button("Voltar", 28)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	header.add_child(back)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	column.add_child(_tabs)
	_hint = UiStyle.label("", 20, false, UiStyle.TEXT_DIM)
	column.add_child(_hint)
	_list = UiStyle.scroll(column)
	SaveManager.shop_changed.connect(_refresh)
	SaveManager.bank_changed.connect(_on_bank_changed)
	SaveManager.accessory_changed.connect(_on_accessory_changed)
	hide()


func open() -> void:
	show()
	_refresh()
	GameState.set_menu_overlay(true)


func close() -> void:
	hide()
	GameState.set_menu_overlay(false)
	AudioManager.play(&"tap")
	closed.emit()


func _on_bank_changed(_bank: int) -> void:
	_refresh()


func _on_accessory_changed(_id: StringName) -> void:
	_refresh()


func _on_tab(kind: int) -> void:
	if kind == _kind:
		return
	_kind = kind
	AudioManager.play(&"tap")
	_refresh()


func _refresh() -> void:
	# fechada não precisa remontar: gastar um item na corrida não pode engasgar o jogo
	if not visible:
		return
	_bank_label.text = "%d" % SaveManager.bank
	for child in _tabs.get_children():
		child.queue_free()
	for entry in TABS:
		var tab := UiStyle.tab(entry[1], entry[0] == _kind)
		tab.pressed.connect(_on_tab.bind(entry[0]))
		_tabs.add_child(tab)
	var hint: String = TAB_HINTS[_kind]
	_hint.text = hint % ShopCatalog.MAX_ITEM_STOCK if _kind == ShopCatalog.Kind.ITEM else hint
	for child in _list.get_children():
		child.queue_free()
	if _kind == ShopCatalog.Kind.ACCESSORY:
		_list.add_child(_make_accessory_grid())
		return
	for id in ShopCatalog.ORDER:
		if ShopCatalog.kind_of(id) == _kind:
			_list.add_child(_make_row(id))


## Cartão de melhoria ou item: miniatura, nome, descrição, nível ou estoque e preço.
func _make_row(id: StringName) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CARD, 22, 12.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	row.add_child(_icon(id, ICON_SIZE))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	text.add_child(UiStyle.label(ShopCatalog.title(id), 28, true))
	var description := UiStyle.label(ShopCatalog.description(id), 20)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(description)
	if ShopCatalog.kind_of(id) == ShopCatalog.Kind.UPGRADE:
		var level := SaveManager.upgrade_level(id)
		var top := ShopCatalog.max_level(id)
		text.add_child(_level_bar(level, top))
		text.add_child(UiStyle.label(MSG_LEVEL % [level, top], 18, false, UiStyle.TEXT_SOFT))
	else:
		var stock := UiStyle.pill(MSG_STOCK % SaveManager.item_count(id), 18, Color(0, 0, 0, 0.25), UiStyle.TEXT_SOFT)
		stock.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		text.add_child(stock)
	var action := _make_action(id)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(action)
	return card


## Adereços em grade: miniatura grande, nome e botão de comprar ou usar.
func _make_accessory_grid() -> Control:
	var grid := GridContainer.new()
	grid.columns = ACCESSORY_COLUMNS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for id in ShopCatalog.ORDER:
		if ShopCatalog.kind_of(id) != ShopCatalog.Kind.ACCESSORY:
			continue
		var wearing := SaveManager.accessory == id
		var secret := ShopCatalog.is_secret(id) and not SaveManager.owns(id)
		var style := UiStyle.box(UiStyle.CARD, 22, 12.0)
		if wearing:
			style.border_color = CARD_EQUIPPED
			style.set_border_width_all(4)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", style)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		card.add_child(column)
		var icon := _secret_icon(ACCESSORY_ICON_SIZE) if secret else _icon(id, ACCESSORY_ICON_SIZE)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(icon)
		var name_label := UiStyle.label(MSG_SECRET_TITLE if secret else ShopCatalog.title(id), 26, true)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(name_label)
		if wearing:
			var badge := UiStyle.pill(MSG_WEARING, 18, CARD_EQUIPPED)
			badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			column.add_child(badge)
		var description := UiStyle.label(MSG_SECRET_HINT if secret else ShopCatalog.description(id), 18, false, UiStyle.TEXT_DIM)
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(description)
		var action := _make_action(id)
		action.size_flags_horizontal = Control.SIZE_FILL
		column.add_child(action)
		grid.add_child(card)
	return grid


## Miniatura 3D sobre um fundo redondo.
func _icon(id: StringName, size: float) -> Control:
	var back := PanelContainer.new()
	back.add_theme_stylebox_override("panel", UiStyle.box(ICON_BACK, int(size / 2.0), 0.0))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_child(ShopPreview.build(id, size))
	return back


## Fundo redondo com uma interrogação, para o adereço secreto.
func _secret_icon(size: float) -> Control:
	var back := PanelContainer.new()
	back.custom_minimum_size = Vector2(size, size)
	back.add_theme_stylebox_override("panel", UiStyle.box(ICON_BACK, int(size / 2.0), 0.0))
	var mark := UiStyle.label("?", 84, true, UiStyle.TEXT_SOFT)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back.add_child(mark)
	return back


## Nível da melhoria em gomos: laranja até o nível comprado.
func _level_bar(level: int, top: int) -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 5)
	for i in top:
		var segment := Panel.new()
		segment.custom_minimum_size = Vector2(0.0, LEVEL_BAR_HEIGHT)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.ORANGE if i < level else Color(1, 1, 1, 0.16), int(LEVEL_BAR_HEIGHT / 2.0), 0.0))
		bar.add_child(segment)
	return bar


## Botão da direita: preço para comprar, ou usar/tirar o adereço comprado.
func _make_action(id: StringName) -> Button:
	if ShopCatalog.kind_of(id) == ShopCatalog.Kind.ACCESSORY and SaveManager.owns(id):
		var wearing := SaveManager.accessory == id
		var toggle := UiStyle.button("Tirar" if wearing else "Usar", 26, UiStyle.GREEN, UiStyle.GREEN_DARK)
		toggle.custom_minimum_size = PRICE_BUTTON_SIZE
		toggle.pressed.connect(_on_equip.bind(&"" if wearing else id))
		return toggle
	if ShopCatalog.is_secret(id):
		var locked := UiStyle.button(MSG_SECRET_BUTTON, 24)
		locked.custom_minimum_size = PRICE_BUTTON_SIZE
		locked.disabled = true
		return locked
	var cost := SaveManager.price_of(id)
	if cost < 0:
		var done := UiStyle.button("Máximo" if ShopCatalog.kind_of(id) == ShopCatalog.Kind.UPGRADE else "Cheio", 24)
		done.custom_minimum_size = PRICE_BUTTON_SIZE
		done.disabled = true
		return done
	var buy := UiStyle.button("", 28)
	buy.custom_minimum_size = PRICE_BUTTON_SIZE
	buy.disabled = cost > SaveManager.bank
	var content := HBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_bottom = -4.0  # acima do degrau do botão
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buy.add_child(content)
	var coin := ShopPreview.build(ShopCatalog.COIN_UPGRADE, COIN_ICON_SIZE)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(coin)
	var price := UiStyle.label("%d" % cost, 28, true)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(price)
	buy.pressed.connect(_on_buy.bind(id))
	return buy


func _on_buy(id: StringName) -> void:
	if SaveManager.buy(id):
		AudioManager.play(&"coin")


func _on_equip(id: StringName) -> void:
	AudioManager.play(&"tap")
	SaveManager.equip(id)
