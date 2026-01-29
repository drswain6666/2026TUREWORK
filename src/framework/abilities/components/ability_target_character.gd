## 角色目标搜索器 (Ability Target Character)
##
## 自动将场景中的角色作为技能目标。
## [br]继承自 [AbilityTargetSearcher]，专用于敌人 AI 技能。
## [br][br]
## [b]使用场景：[/b]
## [br]• 敌人自动锁定角色
## [br]• Boss 技能指向角色
## [br]• 任何需要以角色为目标的技能
## [br][br]
## [b]注意事项：[/b]
## [br]• 通过 "character" 组获取角色节点
## [br]• 需确保角色节点在 "character" 组中
## [br]• 自动同步施法者朝向到角色
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetCharacter
extends AbilityTargetSearcher


func _ready() -> void:
	target_type = TargetType.UNIT_TARGET
	requires_target = true  # 需要角色目标才能施放


## 搜索并返回角色节点
## [br]注意：敌人AI技能不进行范围验证，允许敌人"看到"目标以便追击
func search_targets(_context: AbilityContext) -> Array:
	var character = get_tree().get_first_node_in_group("character")
	if character:
		return [character]
	return []
