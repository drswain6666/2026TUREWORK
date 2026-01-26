## 最近目标搜索器 (Ability Target Nearest)
##
## 自动搜索并锁定最近的敌人作为技能目标。
## [br]继承自 [AbilityTargetSearcher]，通过 [SensorComponent] 获取目标。
## [br][br]
## [b]使用场景：[/b]
## [br]• 自动锁定类技能（如盖伦R）
## [br]• AI 敌人的技能目标选择
## [br]• 无需手动指定目标的攻击技能
## [br][br]
## [b]工作原理：[/b]
## [codeblock]
## 1. 获取施法者的 SensorComponent
## 2. 调用 sensor.get_nearest_enemy()
## 3. 返回找到的最近敌人
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• 施法者必须拥有 [SensorComponent]
## [br]• 搜索范围由 SensorComponent 的配置决定
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetNearest
extends AbilityTargetSearcher


## 搜索最近敌人作为目标
func search_targets(context: AbilityContext) -> Array:
	var caster = context.caster
	if not caster:
		return []
	
	var sensor = caster.get_component(SensorComponent)
	if sensor:
		var target = sensor.get_nearest_enemy()
		if target:
			return [target]
	return []
