extends Node
## Salva no próprio aparelho (user://save.cfg): recordes, biscoitos guardados,
## compras da loja, adereço escolhido, álbum de palavras e opções.

signal high_score_changed(high_score: int)
## Recorde de palavras certas numa corrida (desafios de ortografia).
signal best_words_changed(best_words: int)
## Biscoitos guardados para a loja.
signal bank_changed(bank: int)
## Comprou ou gastou algo da loja (melhoria, item ou adereço).
signal shop_changed
## Trocou o adereço da Paçoca ("" = nenhum).
signal accessory_changed(id: StringName)
## Palavra nova no álbum; page_complete quando fechou a página da grafia.
signal album_word_added(word: String, rule: String, page_complete: bool)
signal voice_hint_changed(enabled: bool)

const SAVE_PATH := "user://save.cfg"
## Biscoitos de prêmio ao completar uma página do álbum.
const ALBUM_PAGE_REWARD := 200

var high_score: int = 0
var best_words: int = 0
var music_volume: float = 0.8
var sfx_volume: float = 1.0
var bank: int = 0
## id da melhoria -> nível comprado
var upgrades: Dictionary = {}
## id do item -> quantos tem
var items: Dictionary = {}
var owned_accessories: Array[StringName] = []
var accessory: StringName = &""
## Palavras completas (maiúsculas) já acertadas.
var album: Array[String] = []
## Dica falada: lê a palavra do desafio em voz alta.
var voice_hint: bool = true


func _ready() -> void:
	load_data()


func submit_score(score: int) -> bool:
	if score <= high_score:
		return false
	high_score = score
	high_score_changed.emit(high_score)
	save_data()
	return true


func submit_words(words: int) -> bool:
	if words <= best_words:
		return false
	best_words = words
	best_words_changed.emit(best_words)
	save_data()
	return true


## Guarda os biscoitos da corrida (ou um prêmio) para gastar na loja.
func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	bank += amount
	bank_changed.emit(bank)
	save_data()


func upgrade_level(id: StringName) -> int:
	return int(upgrades.get(id, 0))


func item_count(id: StringName) -> int:
	return int(items.get(id, 0))


func owns(id: StringName) -> bool:
	return id in owned_accessories


## Preço da próxima compra de id, ou -1 se não dá mais para comprar.
func price_of(id: StringName) -> int:
	return ShopCatalog.price(id, upgrade_level(id), item_count(id), owns(id))


## Compra um nível, um item ou um adereço (que já fica equipado).
func buy(id: StringName) -> bool:
	var cost := price_of(id)
	if cost < 0 or cost > bank:
		return false
	bank -= cost
	match ShopCatalog.kind_of(id):
		ShopCatalog.Kind.UPGRADE:
			upgrades[id] = upgrade_level(id) + 1
		ShopCatalog.Kind.ITEM:
			items[id] = item_count(id) + 1
		ShopCatalog.Kind.ACCESSORY:
			owned_accessories.append(id)
			accessory = id
			accessory_changed.emit(accessory)
	bank_changed.emit(bank)
	shop_changed.emit()
	save_data()
	return true


## Gasta um item, se tiver.
func use_item(id: StringName) -> bool:
	if item_count(id) <= 0:
		return false
	items[id] = item_count(id) - 1
	shop_changed.emit()
	save_data()
	return true


## Equipa um adereço comprado, ou tira com "".
func equip(id: StringName) -> void:
	if id != &"" and not owns(id):
		return
	accessory = id
	accessory_changed.emit(accessory)
	save_data()


## Acertou a palavra: entra no álbum (uma vez). Fechar uma página dá prêmio.
func add_album_word(word: String) -> bool:
	var rule := WordBank.album_rule_of(word)
	if rule.is_empty() or word in album:
		return false
	album.append(word)
	var complete := album_page_count(rule) == WordBank.album_words(rule).size()
	album_word_added.emit(word, rule, complete)
	if complete:
		add_coins(ALBUM_PAGE_REWARD)
	save_data()
	return true


func album_page_count(rule: String) -> int:
	var count := 0
	for word in WordBank.album_words(rule):
		if word in album:
			count += 1
	return count


func set_voice_hint(enabled: bool) -> void:
	voice_hint = enabled
	voice_hint_changed.emit(enabled)
	save_data()


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	high_score = cfg.get_value("progress", "high_score", 0)
	best_words = cfg.get_value("progress", "best_words", 0)
	bank = cfg.get_value("progress", "bank", 0)
	album.assign(cfg.get_value("progress", "album", []))
	upgrades = cfg.get_value("shop", "upgrades", {})
	items = cfg.get_value("shop", "items", {})
	owned_accessories.assign(cfg.get_value("shop", "accessories", []))
	accessory = cfg.get_value("shop", "accessory", &"")
	music_volume = cfg.get_value("options", "music_volume", 0.8)
	sfx_volume = cfg.get_value("options", "sfx_volume", 1.0)
	voice_hint = cfg.get_value("options", "voice_hint", true)


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "high_score", high_score)
	cfg.set_value("progress", "best_words", best_words)
	cfg.set_value("progress", "bank", bank)
	cfg.set_value("progress", "album", album)
	cfg.set_value("shop", "upgrades", upgrades)
	cfg.set_value("shop", "items", items)
	cfg.set_value("shop", "accessories", owned_accessories)
	cfg.set_value("shop", "accessory", accessory)
	cfg.set_value("options", "music_volume", music_volume)
	cfg.set_value("options", "sfx_volume", sfx_volume)
	cfg.set_value("options", "voice_hint", voice_hint)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Não foi possível salvar em %s (erro %d)" % [SAVE_PATH, err])
