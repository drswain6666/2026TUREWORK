## 自身目标搜索器 (Ability Target Self)
##
## 将施法者自己作为技能目标。
## [br]继承自 [AbilityTargetSearcher]，用于需要"自己作为目标"的技能。
## [br][br]
## [b]使用场景：[/b]
## [br]• 需要自己作为目标的其他技能（非自身Buff技能）
## [br]• 不需要外部目标的技能
## [br][br]
## [b]注意：[/b]
## [br]• **自身Buff技能应直接使用 [AbilityApplyBuff] 的 `target_type = SELF`，不需要此组件**
## [br]• 此组件主要用于需要自己作为目标的其他功能组件（如某些需要目标的功能组件）
## [br][br]
## [b]工作原理：[/b]
## [codeblock]
## 直接返回施法者自己作为目标
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetSelf
extends AbilityTargetSearcher


func _ready() -> void:
	target_type = TargetType.SELF
	requires_target = false  # 自己总是存在的，不需要验证


## 返回施法者自己作为目标
func search_targets(context: AbilityContext) -> Array:
	if context.caster:
		return [context.caster]
	return []
