## 音频控制器 (Audio Controller)
##
## 全局单例，统一管理 SFX / UI / BGM 播放。
## [br]对外提供明确分类 API，并保留 play() 兼容旧调用。
extends Node

const CATEGORY_SFX: StringName = &"sfx"
const CATEGORY_UI: StringName = &"ui"
const CATEGORY_BGM: StringName = &"bgm"

const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"music"
const BUS_SFX: StringName = &"sfx"
const BUS_UI: StringName = &"ui"

## SFX 对象池参数
@export var sfx_initial_pool_size: int = 8
@export var sfx_expand_step: int = 2
@export var sfx_max_players: int = 24

## UI 对象池参数
@export var ui_initial_pool_size: int = 6
@export var ui_expand_step: int = 2
@export var ui_max_players: int = 20

var _sfx_players: Array[AudioStreamPlayer2D] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _bgm_tween: Tween
var _event_bus: Node

@onready var _bgm_player: AudioStreamPlayer = get_node_or_null("BGM") as AudioStreamPlayer


func _ready() -> void:
	_setup_sfx_players(sfx_initial_pool_size)
	_setup_ui_players(ui_initial_pool_size)
	_connect_event_bus_signals()


## 兼容层：旧调用默认按 SFX 处理
func play(clip_config: AudioConfig, global_position: Vector2 = Vector2.INF) -> AudioStreamPlayer2D:
	return play_sfx(clip_config, global_position)


## 播放空间音效（SFX）
func play_sfx(clip_config: AudioConfig, world_position: Vector2 = Vector2.INF) -> AudioStreamPlayer2D:
	if clip_config == null:
		return null
	var selected_stream: AudioStream = _pick_stream(clip_config)
	if selected_stream == null:
		return null

	var player: AudioStreamPlayer2D = _acquire_sfx_player()
	if player == null:
		return null

	var resolved_bus: StringName = _resolve_bus(clip_config.bus, BUS_SFX)
	player.stop()
	if world_position != Vector2.INF:
		player.global_position = world_position
	player.stream = selected_stream
	player.volume_db = clip_config.volume_db
	player.max_distance = clip_config.max_distance
	player.pitch_scale = clip_config.pitch_scale
	player.bus = resolved_bus
	player.play()
	return player


## 播放 UI 音效（非空间）
func play_ui(clip_config: AudioConfig) -> AudioStreamPlayer:
	if clip_config == null:
		return null
	var selected_stream: AudioStream = _pick_stream(clip_config)
	if selected_stream == null:
		return null

	var player: AudioStreamPlayer = _acquire_ui_player()
	if player == null:
		return null

	var resolved_bus: StringName = _resolve_bus(clip_config.bus, BUS_UI)
	player.stop()
	player.stream = selected_stream
	player.volume_db = clip_config.volume_db
	player.pitch_scale = clip_config.pitch_scale
	player.bus = resolved_bus
	player.play()
	return player


## 播放 BGM，默认淡出后切歌再淡入
func play_bgm(stream: AudioStream, fade_sec: float = 0.25, loop: bool = true) -> AudioStreamPlayer:
	if _bgm_player == null:
		push_warning("AudioController: 缺少 BGM 播放器节点。")
		return null
	if stream == null:
		await stop_bgm(fade_sec)
		return _bgm_player

	var resolved_bus: StringName = _resolve_bus(BUS_MUSIC, BUS_MASTER)
	_bgm_player.bus = resolved_bus

	if _bgm_player.playing and _bgm_player.stream != stream and fade_sec > 0.0:
		await _fade_bgm_to(-60.0, fade_sec)
		_bgm_player.stop()
	elif _bgm_player.playing and _bgm_player.stream == stream:
		return _bgm_player

	_bgm_player.stream = _prepare_bgm_stream(stream, loop)

	if fade_sec > 0.0:
		_bgm_player.volume_db = -60.0
		_bgm_player.play()
		await _fade_bgm_to(0.0, fade_sec)
	else:
		_bgm_player.volume_db = 0.0
		_bgm_player.play()
	return _bgm_player


func _prepare_bgm_stream(source_stream: AudioStream, loop_enabled: bool) -> AudioStream:
	if source_stream == null:
		return null
	if source_stream is AudioStreamWAV:
		var wav_stream: AudioStreamWAV = source_stream.duplicate()
		if loop_enabled:
			wav_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		else:
			wav_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		return wav_stream
	return source_stream


## 停止 BGM（可淡出）
func stop_bgm(fade_sec: float = 0.2) -> AudioStreamPlayer:
	if _bgm_player == null:
		return null

	if fade_sec > 0.0 and _bgm_player.playing:
		await _fade_bgm_to(-60.0, fade_sec)
	_bgm_player.stop()
	return _bgm_player


func _setup_sfx_players(count: int) -> void:
	for i in range(count):
		var player := AudioStreamPlayer2D.new()
		player.name = "SFXPlayer_%d" % _sfx_players.size()
		player.bus = _resolve_bus(BUS_SFX, BUS_MASTER)
		_sfx_players.push_back(player)
		add_child(player)


func _setup_ui_players(count: int) -> void:
	for i in range(count):
		var player := AudioStreamPlayer.new()
		player.name = "UIPlayer_%d" % _ui_players.size()
		player.bus = _resolve_bus(BUS_UI, BUS_MASTER)
		_ui_players.push_back(player)
		add_child(player)


func _acquire_sfx_player() -> AudioStreamPlayer2D:
	for player in _sfx_players:
		if not player.playing:
			return player

	if _sfx_players.size() < sfx_max_players:
		var grow_count: int = mini(sfx_expand_step, sfx_max_players - _sfx_players.size())
		_setup_sfx_players(grow_count)
		return _acquire_sfx_player()

	# 已达上限且均在播放：打断一条，避免 SFX 被静默丢弃（与 UI 池策略一致）
	for player in _sfx_players:
		if player.playing:
			player.stop()
			return player

	push_warning("AudioController: SFX 播放器已达上限，忽略本次请求。")
	return null


func _acquire_ui_player() -> AudioStreamPlayer:
	for player in _ui_players:
		if not player.playing:
			return player

	if _ui_players.size() < ui_max_players:
		var grow_count: int = mini(ui_expand_step, ui_max_players - _ui_players.size())
		_setup_ui_players(grow_count)
		return _acquire_ui_player()

	# 已达上限且均在播放：打断最早入池的一条，避免 UI 音效被静默丢弃
	if not _ui_players.is_empty():
		var victim: AudioStreamPlayer = _ui_players[0]
		victim.stop()
		return victim

	push_warning("AudioController: UI 播放器已达上限，忽略本次请求。")
	return null


func _pick_stream(clip_config: AudioConfig) -> AudioStream:
	if clip_config.audio_streams.is_empty():
		return null
	var random_idx: int = randi() % clip_config.audio_streams.size()
	return clip_config.audio_streams[random_idx]


func _resolve_bus(requested_bus: StringName, fallback_bus: StringName) -> StringName:
	var target_bus: StringName = requested_bus
	if target_bus == &"" or target_bus == BUS_MASTER:
		target_bus = fallback_bus

	if AudioServer.get_bus_index(target_bus) == -1:
		push_warning("AudioController: 音频总线不存在，回退 Master: %s" % target_bus)
		return BUS_MASTER
	return target_bus


func _fade_bgm_to(target_volume_db: float, duration: float) -> void:
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", target_volume_db, duration)
	await _bgm_tween.finished


func _connect_event_bus_signals() -> void:
	_event_bus = AudioEventBus
	if not is_instance_valid(_event_bus):
		return

	if _event_bus.has_signal("request_play_sound"):
		var callable_play_sound := Callable(self, "_on_request_play_sound")
		if not _event_bus.is_connected("request_play_sound", callable_play_sound):
			_event_bus.connect("request_play_sound", callable_play_sound)

	if _event_bus.has_signal("request_play_bgm"):
		var callable_play_bgm := Callable(self, "_on_request_play_bgm")
		if not _event_bus.is_connected("request_play_bgm", callable_play_bgm):
			_event_bus.connect("request_play_bgm", callable_play_bgm)


func _on_request_play_sound(audio_config: AudioConfig, category: StringName, world_position: Vector2) -> void:
	match category:
		CATEGORY_UI:
			play_ui(audio_config)
		CATEGORY_BGM:
			play_bgm(_pick_stream(audio_config))
		_:
			play_sfx(audio_config, world_position)


func _on_request_play_bgm(audio_stream: AudioStream, fade_sec: float) -> void:
	play_bgm(audio_stream, fade_sec)
