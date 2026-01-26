## 敌人属性资源 (Enemy Stats)
##
## 继承自 [EntityStats]，定义敌人专用的属性配置。
## [br]用于 [Enemy] 及其子类。
class_name EnemyStats
extends EntityStats

@export_group("Reward")
## 击杀奖励金币（暂存，预留给商店系统）
@export var gold_reward: int = 5
