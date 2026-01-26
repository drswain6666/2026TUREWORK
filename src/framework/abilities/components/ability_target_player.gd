## 玩家目标搜索器 (Ability Target Player)
##
## 自动将场景中的玩家作为技能目标。
## [br]继承自 [AbilityTargetSearcher]，专用于敌人 AI 技能。
## [br][br]
## [b]使用场景：[/b]
## [br]• 敌人自动锁定玩家
## [br]• Boss 技能指向玩家
## [br]• 任何需要以玩家为目标的技能
## [br][br]
## [b]注意事项：[/b]
## [br]• 通过 "player" 组获取玩家节点
## [br]• 需确保玩家节点在 "player" 组中
## [br]• 自动同步施法者朝向到玩家
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetPlayer
extends AbilityTargetSearcher


## 搜索并返回玩家节点
func search_targets(_context: AbilityContext) -> Array:
	var player = get_tree().get_first_node_in_group("player")
	if player:
		return [player]
	return []
