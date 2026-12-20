extends Node
## Toca efeitos sonoros e música. Na Fase 0 é só a estrutura;
## os sons entram nas Fases 3 e 4.

const SFX_PLAYERS := 8

var _sfx_pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in SFX_PLAYERS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_sfx_pool.append(player)
	_music = AudioStreamPlayer.new()
	add_child(_music)


func play_sfx(stream: AudioStream, pitch_variation: float = 0.0) -> void:
	if stream == null:
		return
	for player in _sfx_pool:
		if not player.playing:
			player.stream = stream
			player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
			player.volume_db = linear_to_db(SaveManager.sfx_volume)
			player.play()
			return


func play_music(stream: AudioStream) -> void:
	if stream == null or _music.stream == stream:
		return
	_music.stream = stream
	_music.volume_db = linear_to_db(SaveManager.music_volume)
	_music.play()
