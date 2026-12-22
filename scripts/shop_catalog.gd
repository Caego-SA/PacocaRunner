class_name ShopCatalog
extends RefCounted
## Catálogo da loja: melhorias (níveis), itens (gastam um por uso) e
## adereços (compra uma vez, a Paçoca usa um de cada vez).
## Lógica pura, sem nós: testada em tests/run_tests.gd.

enum Kind { UPGRADE, ITEM, ACCESSORY }

const MAGNET_UPGRADE := &"magnet_time"
const CARROT_UPGRADE := &"carrot_time"
const COIN_UPGRADE := &"coin_value"
const SHIELD_ITEM := &"shield"
const TURBO_START_ITEM := &"turbo_start"
const SUNGLASSES := &"sunglasses"
const STRAW_HAT := &"straw_hat"
const FLOWER_CROWN := &"flower_crown"
const PARTY_HAT := &"party_hat"
const BOW := &"bow"
const WITCH_HAT := &"witch_hat"
const ASTRONAUT_HELMET := &"astronaut_helmet"

## Preço dos adereços que não se compram: só se ganham (fase secreta).
const NOT_FOR_SALE := -1

## Segundos a mais por nível das melhorias de duração.
const MAGNET_STEP := 2.0
const CARROT_STEP := 1.0
## Pontos a mais por biscoito, por nível.
const COIN_STEP := 2
const MAX_ITEM_STOCK := 9

## Ordem em que aparecem na loja.
const ORDER: Array[StringName] = [
	MAGNET_UPGRADE, CARROT_UPGRADE, COIN_UPGRADE,
	SHIELD_ITEM, TURBO_START_ITEM,
	SUNGLASSES, BOW, PARTY_HAT, STRAW_HAT, FLOWER_CROWN, WITCH_HAT, ASTRONAUT_HELMET,
]

## id: [tipo, nome, descrição, preço (ou preços por nível)]
const ENTRIES := {
	MAGNET_UPGRADE: [Kind.UPGRADE, "Ímã mais longo", "+2 s de ímã por nível", [150, 300, 600, 1000]],
	CARROT_UPGRADE: [Kind.UPGRADE, "Cenoura mais longa", "+1 s de turbo por nível", [200, 400, 700, 1100]],
	COIN_UPGRADE: [Kind.UPGRADE, "Biscoito valioso", "+2 pontos por biscoito por nível", [250, 500, 900]],
	SHIELD_ITEM: [Kind.ITEM, "Escudo", "Aguenta uma batida e quebra no lugar da Paçoca", 120],
	TURBO_START_ITEM: [Kind.ITEM, "Largada turbo", "Começa a corrida com a cenoura ligada", 150],
	SUNGLASSES: [Kind.ACCESSORY, "Óculos escuros", "Estilo de praia", 300],
	BOW: [Kind.ACCESSORY, "Laço", "Laço rosa na cabeça", 300],
	PARTY_HAT: [Kind.ACCESSORY, "Chapéu de festa", "Listras em espiral e pompom", 450],
	STRAW_HAT: [Kind.ACCESSORY, "Chapéu de palha", "Para a trilha da cachoeira", 600],
	FLOWER_CROWN: [Kind.ACCESSORY, "Coroa de flores", "Hortênsias do calçadão", 800],
	WITCH_HAT: [Kind.ACCESSORY, "Chapéu de bruxa", "Ponta torta e estrela dourada", 1000],
	ASTRONAUT_HELMET: [Kind.ACCESSORY, "Capacete de astronauta", "Prêmio da fase secreta no espaço", NOT_FOR_SALE],
}


static func kind_of(id: StringName) -> int:
	return ENTRIES[id][0]


static func title(id: StringName) -> String:
	return ENTRIES[id][1]


static func description(id: StringName) -> String:
	return ENTRIES[id][2]


## Adereço que não está à venda: precisa ser desbloqueado no jogo.
static func is_secret(id: StringName) -> bool:
	return kind_of(id) == Kind.ACCESSORY and int(ENTRIES[id][3]) == NOT_FOR_SALE


## Nível máximo de uma melhoria (0 para o resto).
static func max_level(id: StringName) -> int:
	return (ENTRIES[id][3] as Array).size() if kind_of(id) == Kind.UPGRADE else 0


## Preço da próxima compra: o próximo nível da melhoria, ou o preço fixo.
## -1 quando não dá mais para comprar (melhoria no máximo, estoque cheio, adereço já comprado).
static func price(id: StringName, level: int = 0, stock: int = 0, owned: bool = false) -> int:
	var cost = ENTRIES[id][3]
	match kind_of(id):
		Kind.UPGRADE:
			return -1 if level >= (cost as Array).size() else int(cost[level])
		Kind.ITEM:
			return -1 if stock >= MAX_ITEM_STOCK else int(cost)
		_:
			return -1 if owned else int(cost)


static func magnet_duration(base: float, level: int) -> float:
	return base + MAGNET_STEP * level


static func carrot_duration(base: float, level: int) -> float:
	return base + CARROT_STEP * level


static func coin_score(base: int, level: int) -> int:
	return base + COIN_STEP * level
