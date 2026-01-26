## 音频配置资源 (Audio Config)
##
## 存储音频播放相关的配置参数。
## [br]被 [AudioController] 使用来播放音效。
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## @export var attack_sound: AudioConfig
## AudioController.play(attack_sound, global_position)
## [/codeblock]
class_name AudioConfig
extends Resource

## 音频流列表（随机选择一个播放）
@export var audio_streams: Array[AudioStream] = []

## 音量（分贝）
@export var volume_db: float = 0.0

## 最大听觉距离（空间音效用）
@export var max_distance: float = 2000.0

## 音调缩放（1.0 为原始音调）
@export var pitch_scale: float = 1.0

## 是否自动播放
@export var autoplay: bool = false

## 音频总线名称
@export var bus: StringName = "Master"
