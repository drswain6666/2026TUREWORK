## @deprecated
## 命中盒开关组件 (Ability Hitbox Toggle) — 已废弃，请勿在新场景中使用。
##
## 触发盒时序已完全迁移至 Ability 三阶段计时器（WINDUP / ACTIVE / RECOVERY）。
## [br]该组件保留仅为兼容旧场景，所有 @export 字段不再生效，_activate 为 no-op。
## [br][br]
## [b]迁移指南：[/b]
## [br]• 删除场景中所有 AbilityHitboxToggle 节点
## [br]• 通过 AbilityStats 的 windup_duration / active_duration / recovery_duration 配置时序
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityHitboxToggle
extends AbilityComponent

## @deprecated 不再生效，保留仅为序列化兼容
@export var periodic_mode: bool = false
## @deprecated 不再生效，保留仅为序列化兼容
@export var duration: float = 0.2
## @deprecated 不再生效，保留仅为序列化兼容
@export var tick_interval: float = 0.5
## @deprecated 不再生效，保留仅为序列化兼容
@export var total_duration: float = 3.0
## @deprecated 不再生效，保留仅为序列化兼容
@export var immediate_first_tick: bool = true


func _activate(_context: AbilityContext) -> void:
	# 触发盒时序由 Ability 三阶段计时器统一控制，此处不再执行任何逻辑。
	return
