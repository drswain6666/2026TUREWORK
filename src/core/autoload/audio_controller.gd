## 音频控制器 (Audio Controller)
##
## 全局单例，管理音频播放器池并播放音效。
## [br]使用对象池模式避免频繁创建/销毁播放器。
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## AudioController.play(my_audio_config, global_position)
## [/codeblock]
extends Node

## 初始播放器池大小
var buffer_size: int = 5

## 可用的音频播放器列表
var available_players: Array[AudioStreamPlayer2D] = []


func _ready() -> void:
	_setup_audio_players()


## 初始化音频播放器池
func _setup_audio_players() -> void:
	for i in range(buffer_size):
		var audio_player := AudioStreamPlayer2D.new()
		available_players.push_back(audio_player)
		add_child(audio_player)


## 获取一个可用的播放器
## @return 可用的播放器，如果都在播放则返回 null
func _get_available_player() -> AudioStreamPlayer2D:
	# 使用 find_custom 查找第一个没有播放的播放器
	var player_idx: int = available_players.find_custom(func(player: AudioStreamPlayer2D) -> bool:
		return not player.playing
	)

	if player_idx > -1:
		return available_players[player_idx]
	else:
		return null


## 播放音效
## [br][br]
## @param clip_config 音频配置资源
## @param global_position 播放位置（可选，用于空间音效）
## @return 使用的音频播放器
func play(clip_config: AudioConfig, global_position: Vector2 = Vector2.INF) -> AudioStreamPlayer2D:
	if clip_config == null:
		return null
	
	var audio_streams: Array = clip_config.audio_streams
	if audio_streams.is_empty():
		return null

	var audio_player: AudioStreamPlayer2D = _get_available_player()

	if audio_player == null:
		# 如果所有的音频播放器都被占用了，则再创建新的音频播放器
		_setup_audio_players()
		audio_player = _get_available_player()

	var random_idx: int = randi() % clip_config.audio_streams.size()

	audio_player.stop()

	if global_position != Vector2.INF:
		audio_player.global_position = global_position

	audio_player.stream = clip_config.audio_streams[random_idx]
	audio_player.volume_db = clip_config.volume_db
	audio_player.max_distance = clip_config.max_distance
	audio_player.pitch_scale = clip_config.pitch_scale
	audio_player.bus = clip_config.bus
	audio_player.play()

	return audio_player
