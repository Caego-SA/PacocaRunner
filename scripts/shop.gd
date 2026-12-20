extends Control
## Loja: gasta os biscoitos guardados em melhorias, itens e adereços.
## Lê e compra pelo SaveManager; os preços vêm do ShopCatalog.

signal closed

const SECTIONS := [
	[ShopCatalog.Kind.UPGRADE, "Melhorias"],
	[ShopCatalog.Kind.ITEM, "Itens (um por uso)"],
	[ShopCatalog.Kind.ACCESSORY, "Adereços"],
]
const MSG_BANK := "Biscoitos: %d"
const MSG_LEVEL := "Nível %d de %d"
const MSG_STOCK := "Você tem: %d"
const LEVEL_DOT_FULL := "●"
const LEVEL_DOT_EMPTY := "○"

var _bank_label: Label
var _list: VBoxContainer


func _ready() -> void:
	var column := UiStyle.overlay(self)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := UiStyle.label("Loja", 56, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := UiStyle.button("Voltar", 28)
	back.pressed.connect(close)
	header.add_child(back)
	_bank_label = UiStyle.label("", 32, true, UiStyle.TEXT_SOFT)
	column.add_child(_bank_label)
	_list = UiStyle.scroll(column)
	SaveManager.shop_changed.connect(_refresh)
	SaveManager.bank_changed.connect(_on_bank_changed)
	SaveManager.accessory_changed.connect(_on_accessory_changed)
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


func _on_bank_changed(_bank: int) -> void:
	_refresh()


func _on_accessory_changed(_id: StringName) -> void:
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	_bank_label.text = MSG_BANK % SaveManager.bank
	for child in _list.get_children():
		child.queue_free()
	for section in SECTIONS:
		_list.add_child(UiStyle.label(section[1], 30, true, UiStyle.TEXT_SOFT))
		for id in ShopCatalog.ORDER:
			if ShopCatalog.kind_of(id) == section[0]:
				_list.add_child(_make_row(id))


func _make_row(id: StringName) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CARD, 20, 14.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", -2)
	row.add_child(text)
	text.add_child(UiStyle.label(ShopCatalog.title(id), 28, true))
	var description := UiStyle.label(ShopCatalog.description(id), 20)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(description)
	var status := _status_text(id)
	if not status.is_empty():
		text.add_child(UiStyle.label(status, 20, false, UiStyle.TEXT_SOFT))
	row.add_child(_make_action(id))
	return card


func _status_text(id: StringName) -> String:
	match ShopCatalog.kind_of(id):
		ShopCatalog.Kind.UPGRADE:
			var level := SaveManager.upgrade_level(id)
			var top := ShopCatalog.max_level(id)
			return LEVEL_DOT_FULL.repeat(level) + LEVEL_DOT_EMPTY.repeat(top - level) + "  " + MSG_LEVEL % [level, top]
		ShopCatalog.Kind.ITEM:
			return MSG_STOCK % SaveManager.item_count(id)
	return ""


## Botão da direita: preço para comprar, ou usar/tirar o adereço comprado.
func _make_action(id: StringName) -> Button:
	if ShopCatalog.kind_of(id) == ShopCatalog.Kind.ACCESSORY and SaveManager.owns(id):
		var wearing := SaveManager.accessory == id
		var toggle := UiStyle.button("Tirar" if wearing else "Usar", 26, UiStyle.GREEN, UiStyle.GREEN_DARK)
		toggle.pressed.connect(_on_equip.bind(&"" if wearing else id))
		return toggle
	var cost := SaveManager.price_of(id)
	if cost < 0:
		var done := UiStyle.button("Máximo" if ShopCatalog.kind_of(id) == ShopCatalog.Kind.UPGRADE else "Cheio", 24)
		done.disabled = true
		return done
	var buy := UiStyle.button("%d" % cost, 28)
	buy.disabled = cost > SaveManager.bank
	buy.pressed.connect(_on_buy.bind(id))
	return buy


func _on_buy(id: StringName) -> void:
	if SaveManager.buy(id):
		AudioManager.play(&"coin")


func _on_equip(id: StringName) -> void:
	AudioManager.play(&"tap")
	SaveManager.equip(id)
