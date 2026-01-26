## 鼠标位置目标搜索器 (Ability Target Cursor)
##
## 将鼠标当前位置作为技能的目标点。
## [br]继承自 [AbilityTargetSearcher]，用于指向性技能。
## [br][br]
## [b]使用场景：[/b]
## [br]• 指向性技能（Skillshot）
## [br]• 投射物发射方向
## [br]• 地点目标技能（点地板施法）
## [br][br]
## [b]返回值：[/b]
## [br]返回一个包含鼠标世界坐标 [Vector2] 的数组。
## [br]注意返回的是位置而非实体。
## [br][br]
## [b]配合组件：[/b]
## [br]通常与 [AbilitySpawnManifest] 配合，生成指向鼠标方向的投射物。
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetCursor
extends AbilityTargetSearcher


## 返回鼠标世界坐标作为目标
func search_targets(_context: AbilityContext) -> Array:
	var mouse_pos = get_window().get_camera_2d().get_global_mouse_position()
	return [mouse_pos]
