## 音效播放组件 (Ability Play Sound)
##
## 技能激活时播放指定音效。
## [br]使用 [AudioController] 在施法者位置播放 2D 音效。
## [br][br]
## [b]功能特性：[/b]
## [br]• 支持 [AudioConfig] 配置（音量、音调随机等）
## [br]• 在施法者位置播放（支持空间音效）
## [br][br]
## [b]配置步骤：[/b]
## [br]1. 创建 AudioConfig 资源
## [br]2. 配置音频流和参数
## [br]3. 将资源赋值给 [member audio_config]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityPlaySound
extends AbilityComponent

## 音效配置资源。
## [br]包含音频流、音量、音调等设置。
@export var audio_config: AudioConfig


func _activate(context: AbilityContext) -> void:
	AudioEventBus.emit_request_play_sfx_sound(audio_config, context.caster.global_position)


func should_execute_in_phase(phase: Ability.CastPhase) -> bool:
	return phase == Ability.CastPhase.WINDUP
