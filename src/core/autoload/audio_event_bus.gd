## 音频域事件总线（由 [AudioController] 消费）
extends Node

## 请求播放音效（category: sfx/ui/bgm）
@warning_ignore("unused_signal")
signal request_play_sound(audio_config: AudioConfig, category: StringName, world_position: Vector2)
## 请求播放 BGM
@warning_ignore("unused_signal")
signal request_play_bgm(audio_stream: AudioStream, fade_sec: float)
