extends Node
## Salva recorde e opções em user://save.cfg, no próprio aparelho.

signal high_score_changed(high_score: int)

const SAVE_PATH := "user://save.cfg"

var high_score: int = 0
var music_volume: float = 0.8
var sfx_volume: float = 1.0


func _ready() -> void:
	load_data()


func submit_score(score: int) -> bool:
	if score <= high_score:
		return false
	high_score = score
	high_score_changed.emit(high_score)
	save_data()
	return true


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	high_score = cfg.get_value("progress", "high_score", 0)
	music_volume = cfg.get_value("options", "music_volume", 0.8)
	sfx_volume = cfg.get_value("options", "sfx_volume", 1.0)


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "high_score", high_score)
	cfg.set_value("options", "music_volume", music_volume)
	cfg.set_value("options", "sfx_volume", sfx_volume)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Não foi possível salvar em %s (erro %d)" % [SAVE_PATH, err])
