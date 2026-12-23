extends Node
## Salva no próprio aparelho (user://save.cfg): recordes, biscoitos guardados,
## compras da loja, adereço escolhido, álbum de palavras e opções (volumes e
## mudos da música, da dica falada e dos sons).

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
## Ganhou um adereço que não se compra (o capacete da fase secreta).
signal accessory_unlocked(id: StringName)
signal voice_hint_changed(enabled: bool)
## Mudou um volume ou um mudo (música, dica falada ou sons).
signal audio_options_changed
## Apagou recordes, biscoitos, compras e álbum (as opções ficam).
signal progress_reset

## Canais de som com volume e mudo próprios.
enum Channel { MUSIC, VOICE, SFX }

const SAVE_PATH := "user://save.cfg"
## Biscoitos de prêmio ao completar uma página do álbum.
const ALBUM_PAGE_REWARD := 200
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SFX_VOLUME := 1.0
const DEFAULT_VOICE_VOLUME := 1.0

## Onde salvar (os testes usam outro arquivo).
var save_path: String = SAVE_PATH

var high_score: int = 0
var best_words: int = 0
## Volumes de 0 a 1 e mudos de cada canal.
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var voice_volume: float = DEFAULT_VOICE_VOLUME
var music_muted: bool = false
var sfx_muted: bool = false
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


## Ganha um adereço sem pagar (uma vez); já fica equipado, como na compra.
func unlock_accessory(id: StringName) -> bool:
	if owns(id):
		return false
	owned_accessories.append(id)
	accessory = id
	accessory_changed.emit(accessory)
	shop_changed.emit()
	accessory_unlocked.emit(id)
	save_data()
	return true


## Ganha um item sem pagar (escudo achado na pista). false se o estoque está cheio.
func add_item(id: StringName) -> bool:
	if item_count(id) >= ShopCatalog.MAX_ITEM_STOCK:
		return false
	items[id] = item_count(id) + 1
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


## Volume de um canal de 0 a 1.
func volume(channel: Channel) -> float:
	match channel:
		Channel.MUSIC:
			return music_volume
		Channel.VOICE:
			return voice_volume
	return sfx_volume


## Mudo de um canal. O da dica falada é a própria dica desligada.
func is_muted(channel: Channel) -> bool:
	match channel:
		Channel.MUSIC:
			return music_muted
		Channel.VOICE:
			return not voice_hint
	return sfx_muted


## Volume que toca de verdade: zero quando o canal está mudo.
func effective_volume(channel: Channel) -> float:
	return 0.0 if is_muted(channel) else volume(channel)


func set_volume(channel: Channel, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	match channel:
		Channel.MUSIC:
			music_volume = value
		Channel.VOICE:
			voice_volume = value
		Channel.SFX:
			sfx_volume = value
	audio_options_changed.emit()
	save_data()


func set_muted(channel: Channel, muted: bool) -> void:
	match channel:
		Channel.MUSIC:
			music_muted = muted
		Channel.VOICE:
			voice_hint = not muted
			voice_hint_changed.emit(voice_hint)
		Channel.SFX:
			sfx_muted = muted
	audio_options_changed.emit()
	save_data()


## Começa do zero: recordes, biscoitos guardados, melhorias, itens, adereços e
## álbum. Volumes, mudos e dica falada continuam como estão.
func reset_progress() -> void:
	high_score = 0
	best_words = 0
	bank = 0
	upgrades = {}
	items = {}
	owned_accessories.clear()
	accessory = &""
	album.clear()
	save_data()
	high_score_changed.emit(high_score)
	best_words_changed.emit(best_words)
	bank_changed.emit(bank)
	shop_changed.emit()
	accessory_changed.emit(accessory)
	progress_reset.emit()


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	high_score = cfg.get_value("progress", "high_score", 0)
	best_words = cfg.get_value("progress", "best_words", 0)
	bank = cfg.get_value("progress", "bank", 0)
	album.assign(cfg.get_value("progress", "album", []))
	upgrades = cfg.get_value("shop", "upgrades", {})
	items = cfg.get_value("shop", "items", {})
	owned_accessories.assign(cfg.get_value("shop", "accessories", []))
	accessory = cfg.get_value("shop", "accessory", &"")
	music_volume = cfg.get_value("options", "music_volume", DEFAULT_MUSIC_VOLUME)
	sfx_volume = cfg.get_value("options", "sfx_volume", DEFAULT_SFX_VOLUME)
	voice_volume = cfg.get_value("options", "voice_volume", DEFAULT_VOICE_VOLUME)
	music_muted = cfg.get_value("options", "music_muted", false)
	sfx_muted = cfg.get_value("options", "sfx_muted", false)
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
	cfg.set_value("options", "voice_volume", voice_volume)
	cfg.set_value("options", "music_muted", music_muted)
	cfg.set_value("options", "sfx_muted", sfx_muted)
	cfg.set_value("options", "voice_hint", voice_hint)
	var err := cfg.save(save_path)
	if err != OK:
		push_warning("Não foi possível salvar em %s (erro %d)" % [save_path, err])
