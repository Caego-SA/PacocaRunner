class_name WordBank
extends RefCounted
## Banco de palavras dos desafios de ortografia (s, ss, ç, z, j, g, r, rr, x, ch).
## Cada palavra tem uma lacuna "_", a resposta certa e duas erradas.
## As erradas foram escolhidas para nunca formar outra palavra que exista
## (nada de caça/casa, preso/preço, caro/carro).
## Lógica pura, sem nós: testada em tests/run_tests.gd.

const BLANK := "_"
## Como a lacuna aparece na tela.
const BLANK_DISPLAY := "__"
## Grafias que podem aparecer como opção.
const ALLOWED := ["s", "ss", "ç", "z", "j", "g", "r", "rr", "x", "ch"]
## Quantas palavras recentes não podem se repetir.
const RECENT_LIMIT := 12

## [palavra com lacuna, resposta, errada, errada]
const WORDS := [
	# s, ss, ç, z
	["me_a", "s", "z", "ss"],
	["ro_a", "s", "z", "ss"],
	["cami_a", "s", "z", "ç"],
	["pe_ado", "s", "z", "ç"],
	["can_ado", "s", "ç", "z"],
	["bol_a", "s", "ç", "ss"],
	["de_erto", "s", "z", "ss"],
	["ca_amento", "s", "z", "ç"],
	["tri_te", "s", "z", "ss"],
	["ve_tido", "s", "z", "ç"],
	["pre_ente", "s", "z", "ç"],
	["pá_aro", "ss", "s", "ç"],
	["pe_oa", "ss", "s", "ç"],
	["o_o", "ss", "s", "ç"],
	["gira_ol", "ss", "s", "ç"],
	["pa_ar", "ss", "s", "ç"],
	["ma_ã", "ç", "ss", "s"],
	["cora_ão", "ç", "ss", "s"],
	["a_úcar", "ç", "ss", "s"],
	["pa_oca", "ç", "ss", "s"],
	["cabe_a", "ç", "ss", "s"],
	["dan_a", "ç", "s", "ss"],
	["mo_o", "ç", "s", "ss"],
	["peda_o", "ç", "ss", "s"],
	["ca_ula", "ç", "ss", "z"],
	["bele_a", "z", "s", "ç"],
	["a_ul", "z", "s", "ss"],
	["pra_er", "z", "s", "ss"],
	["vi_inho", "z", "s", "ss"],
	["ra_ão", "z", "s", "ss"],
	["a_eite", "z", "s", "ss"],
	["do_e", "z", "ss", "ç"],
	# j, g
	["_irafa", "g", "j", "r"],
	["_ente", "g", "j", "z"],
	["be_e", "g", "j", "r"],
	["_eladeira", "g", "j", "z"],
	["má_ico", "g", "j", "r"],
	["tan_erina", "g", "j", "r"],
	["_eleia", "g", "j", "r"],
	["ti_ela", "g", "j", "r"],
	["_anela", "j", "g", "z"],
	["lo_a", "j", "z", "s"],
	["ca_u", "j", "g", "r"],
	["_acaré", "j", "g", "r"],
	["an_o", "j", "g", "s"],
	["_oelho", "j", "g", "r"],
	["ho_e", "j", "g", "s"],
	["_iboia", "j", "g", "r"],
	["su_eira", "j", "g", "s"],
	# r, rr
	["ba_ata", "r", "rr", "s"],
	["ama_elo", "r", "rr", "s"],
	["ma_ido", "r", "rr", "s"],
	["ca_amelo", "r", "rr", "s"],
	["ga_oto", "r", "rr", "s"],
	["ca_amujo", "r", "rr", "ss"],
	["ba_ulho", "r", "rr", "s"],
	["ca_oça", "rr", "r", "s"],
	["ga_afa", "rr", "r", "ss"],
	["ba_iga", "rr", "r", "z"],
	["co_ida", "rr", "r", "j"],
	["so_iso", "rr", "r", "z"],
	["bu_o", "rr", "r", "s"],
	["a_oz", "rr", "r", "s"],
	["te_a", "rr", "ss", "z"],
	# x, ch
	["_ícara", "x", "ch", "s"],
	["abaca_i", "x", "ch", "s"],
	["pei_e", "x", "ch", "s"],
	["cai_a", "x", "ch", "ss"],
	["bru_a", "x", "ch", "s"],
	["amei_a", "x", "ch", "s"],
	["en_ame", "x", "ch", "s"],
	["li_o", "x", "ch", "j"],
	["me_erica", "x", "ch", "s"],
	["pu_ar", "x", "ch", "s"],
	["_uva", "ch", "x", "s"],
	["_ocolate", "ch", "x", "s"],
	["_ave", "ch", "x", "s"],
	["_inelo", "ch", "x", "s"],
	["fle_a", "ch", "x", "s"],
	["bola_a", "ch", "x", "s"],
	["mo_ila", "ch", "x", "s"],
	["_apéu", "ch", "x", "s"],
	["ca_orro", "ch", "x", "s"],
	["ca_oeira", "ch", "x", "s"],
]


## Um desafio sorteado: a palavra com lacuna e uma opção por faixa.
class Challenge:
	extends RefCounted
	var pattern: String ## palavra com "_" no lugar da lacuna
	var answer: String
	var options: Array[String] = [] ## opção de cada faixa (0 esquerda, 1 meio, 2 direita)
	var correct_lane := 0

	## Palavra com a lacuna, em maiúsculas, para mostrar na tela.
	func display() -> String:
		return pattern.to_upper().replace(BLANK, BLANK_DISPLAY)

	## Palavra completa, em maiúsculas.
	func full_word() -> String:
		return pattern.replace(BLANK, answer).to_upper()


var rng: RandomNumberGenerator
var _recent: Array[int] = []


func _init(shared_rng: RandomNumberGenerator = null) -> void:
	rng = shared_rng if shared_rng else RandomNumberGenerator.new()


## Sorteia uma palavra (sem repetir as últimas) e embaralha as opções nas faixas.
func pick() -> Challenge:
	var candidates: Array[int] = []
	for i in WORDS.size():
		if i not in _recent:
			candidates.append(i)
	var index := candidates[rng.randi_range(0, candidates.size() - 1)]
	_recent.append(index)
	if _recent.size() > mini(RECENT_LIMIT, WORDS.size() - 1):
		_recent.pop_front()
	return make_challenge(index)


func make_challenge(index: int) -> Challenge:
	var entry: Array = WORDS[index]
	var challenge := Challenge.new()
	challenge.pattern = entry[0]
	challenge.answer = entry[1]
	var options: Array[String] = [entry[1], entry[2], entry[3]]
	# embaralha com o rng próprio (Array.shuffle usa o rng global)
	for i in range(options.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := options[i]
		options[i] = options[j]
		options[j] = swap
	challenge.options = options
	challenge.correct_lane = options.find(challenge.answer)
	return challenge


## Páginas do álbum de palavras: uma por grafia, nesta ordem.
const ALBUM_RULES: Array[String] = ["s", "ss", "ç", "z", "g", "j", "r", "rr", "x", "ch"]


## Palavras completas (em maiúsculas) cuja resposta é a grafia `rule`.
static func album_words(rule: String) -> Array[String]:
	var words: Array[String] = []
	for entry in WORDS:
		if entry[1] == rule:
			words.append(String(entry[0]).replace(BLANK, entry[1]).to_upper())
	return words


## Grafia (página do álbum) de uma palavra completa, ou "" se não estiver no banco.
static func album_rule_of(word: String) -> String:
	for entry in WORDS:
		if String(entry[0]).replace(BLANK, entry[1]).to_upper() == word:
			return entry[1]
	return ""


## Letras com acento ou cedilha e a letra simples de cada uma, na mesma ordem.
const ACCENTED := "áàâãéêíóôõúç"
const PLAIN := "aaaaeeiooouc"


## Nome do arquivo da gravação da palavra: minúsculas, sem acento nem cedilha.
static func audio_name(word: String) -> String:
	var plain := word.to_lower()
	for i in ACCENTED.length():
		plain = plain.replace(ACCENTED[i], PLAIN[i])
	return plain


## Posição (a partir de 0) da lacuna dentro da palavra completa, ou -1 se não estiver no banco.
static func album_gap(word: String) -> int:
	for entry in WORDS:
		if String(entry[0]).replace(BLANK, entry[1]).to_upper() == word:
			return String(entry[0]).find(BLANK)
	return -1
