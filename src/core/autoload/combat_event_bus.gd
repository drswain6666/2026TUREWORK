## 战斗 / 操控域事件总线（技能施放、角色就绪、生命与能量、选敌、震屏等）
extends Node

## 请求释放技能
@warning_ignore("unused_signal")
signal play_cast_ability(ability: Ability)
## 请求升级技能（来自技能栏 UI）
@warning_ignore("unused_signal")
signal request_upgrade_skill(entity: Node, skill_id: StringName)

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

## 请求屏幕震动
@warning_ignore("unused_signal")
signal screen_shake(strength: float, duration: float)

## 实体被选中（用于查看信息）
@warning_ignore("unused_signal")
signal entity_selected(entity: Node)

## 取消实体选中
@warning_ignore("unused_signal")
signal entity_deselected()

## 敌方单位死亡（用于内嵌被动等）；[param killed_by_basic_attack] 表示最后一击是否来自击杀者的普攻技能。
@warning_ignore("unused_signal")
signal enemy_slain(victim: Node, killer: Node, killed_by_basic_attack: bool)

