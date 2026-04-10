## 音频域事件总线（由 [AudioController] 消费）
extends Node

const CATEGORY_SFX: StringName = &"sfx"
const CATEGORY_UI: StringName = &"ui"
const CATEGORY_BGM: StringName = &"bgm"

## 请求播放音效（category: sfx/ui/bgm）
@warning_ignore("unused_signal")
signal request_play_sound(audio_config: AudioConfig, category: StringName, world_position: Vector2)
## 请求播放 BGM
@warning_ignore("unused_signal")
signal request_play_bgm(audio_stream: AudioStream, fade_sec: float)


func emit_request_play_sound(audio_config: AudioConfig, category: StringName, world_position: Vector2) -> void:
	if audio_config == null:
		push_warning("[AudioEventBus] request_play_sound ignored: audio_config is null")
		return
	request_play_sound.emit(audio_config, category, world_position)


func emit_request_play_ui_sound(audio_config: AudioConfig) -> void:
	emit_request_play_sound(audio_config, CATEGORY_UI, Vector2.ZERO)


func emit_request_play_sfx_sound(audio_config: AudioConfig, world_position: Vector2 = Vector2.ZERO) -> void:
	emit_request_play_sound(audio_config, CATEGORY_SFX, world_position)


func emit_request_play_bgm(audio_stream: AudioStream, fade_sec: float) -> void:
	if audio_stream == null:
		push_warning("[AudioEventBus] request_play_bgm ignored: audio_stream is null")
		return
	request_play_bgm.emit(audio_stream, maxf(0.0, fade_sec))
