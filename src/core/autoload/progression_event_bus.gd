## 成长 / 技能养成域事件总线（经验、等级、技能点与升级态、属性调试）
extends Node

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

## 角色属性变化（用于调试面板等）
@warning_ignore("unused_signal")
signal character_stat_changed(stat_type: int, old_value: float, new_value: float)
