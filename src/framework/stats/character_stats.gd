## 角色属性资源 (Character Stats)
##
## 继承自 [EntityStats]，定义角色专用的属性配置。
## [br]用于 [Character] 及其子类（如 [Garen]、[Vayne]）。
class_name CharacterStats
extends EntityStats

@export_group("移动配置")
## 脚步声间隔：角色移动时触发脚步声的时间频率（秒）。
@export var footstep_interval: float = 0.3
