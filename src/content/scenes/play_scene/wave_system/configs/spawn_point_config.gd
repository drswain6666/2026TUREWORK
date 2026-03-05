## 刷怪点配置 (Spawn Point Config)
##
## 由策划手动配置刷怪点，供波次按 ID 选择。
## [br]position 使用世界坐标；建议配合编辑器预览节点校对点位。
class_name SpawnPointConfig
extends Resource

## 刷怪点唯一 ID
@export var point_id: String = ""

## 世界坐标
@export var position: Vector2 = Vector2.ZERO


## 刷怪点配置合法性校验。
func is_valid_config() -> bool:
	return not point_id.is_empty()
