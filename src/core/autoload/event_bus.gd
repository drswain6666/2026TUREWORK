## 全局事件总线 (Event Bus)
##
## 用于跨系统、跨模块的解耦通信。
## [br]所有全局事件都通过此单例发送和监听。
extends Node

# ========== 技能相关信号 ==========

## 请求释放技能
@warning_ignore("unused_signal")
signal play_cast_ability(ability: Ability)
## 请求升级技能（来自技能栏 UI）
@warning_ignore("unused_signal")
signal request_upgrade_skill(entity: Node, skill_id: StringName)

# ========== 角色相关信号 ==========

## 角色准备就绪
@warning_ignore("unused_signal")
signal character_ready(character: Node)

## 角色生命值变化
@warning_ignore("unused_signal")
signal character_health_changed(current_health: float, max_health: float)
## 角色能量值变化
@warning_ignore("unused_signal")
signal character_energy_changed(entity: Node, current_energy: float, max_energy: float)
## 角色能量耗尽
@warning_ignore("unused_signal")
signal character_energy_empty()
## 角色能量回满
@warning_ignore("unused_signal")
signal character_energy_full()

## 角色属性变化（用于调试面板）
@warning_ignore("unused_signal")
signal character_stat_changed(stat_type: int, old_value: float, new_value: float)

# ========== 成长相关信号 ==========

## 成长初始化完成
@warning_ignore("unused_signal")
signal progression_initialized(entity: Node, current_level: int, max_level: int, current_exp: int, required_exp: int)
## 经验变化
@warning_ignore("unused_signal")
signal experience_changed(entity: Node, current_exp: int, required_exp: int, fill_ratio: float)
## 等级提升
@warning_ignore("unused_signal")
signal level_up(entity: Node, old_level: int, new_level: int)
## 技能点变化
@warning_ignore("unused_signal")
signal skill_points_changed(entity: Node, available_points: int)
## 技能等级变化
@warning_ignore("unused_signal")
signal skill_level_changed(entity: Node, skill_id: StringName, old_level: int, new_level: int)
## 单技能可升级状态变化
@warning_ignore("unused_signal")
signal skill_upgrade_state_changed(entity: Node, skill_id: StringName, can_upgrade: bool, current_level: int, max_level: int)
## 全局可升级状态变化
@warning_ignore("unused_signal")
signal global_skill_upgrade_state_changed(entity: Node, can_upgrade_any: bool)

# ========== 相机相关信号 ==========

## 请求屏幕震动
@warning_ignore("unused_signal")
signal screen_shake(strength: float, duration: float)

# ========== 音频相关信号 ==========

## 请求播放音效（category: sfx/ui/bgm）
@warning_ignore("unused_signal")
signal request_play_sound(audio_config: AudioConfig, category: StringName, world_position: Vector2)
## 请求播放 BGM
@warning_ignore("unused_signal")
signal request_play_bgm(audio_stream: AudioStream, fade_sec: float)

# ========== 实体交互信号 ==========

## 实体被选中（用于查看信息）
@warning_ignore("unused_signal")
signal entity_selected(entity: Node)

## 取消实体选中
@warning_ignore("unused_signal")
signal entity_deselected()
