## 全局事件总线 (Event Bus)
##
## 用于跨系统、跨模块的解耦通信。
## [br]所有全局事件都通过此单例发送和监听。
extends Node

# ========== 技能相关信号 ==========

## 请求释放技能
signal play_cast_ability(ability: Ability)

# ========== 角色相关信号 ==========

## 角色准备就绪
signal character_ready(character: Node)

## 角色生命值变化
signal character_health_changed(current_health: float, max_health: float)
## 角色能量值变化
signal character_energy_changed(current_energy: float, max_energy: float)
## 角色能量耗尽
signal character_energy_empty()
## 角色能量回满
signal character_energy_full()

## 角色属性变化（用于调试面板）
signal character_stat_changed(stat_type: int, old_value: float, new_value: float)

# ========== 相机相关信号 ==========

## 请求屏幕震动
signal screen_shake(strength: float, duration: float)

# ========== 实体交互信号 ==========

## 实体被选中（用于查看信息）
signal entity_selected(entity: Node)

## 取消实体选中
signal entity_deselected()
