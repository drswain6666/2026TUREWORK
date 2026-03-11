## 敌人属性资源 (Enemy Stats)
##
## 继承自 [EntityStats]，定义敌人专用的属性配置。
## [br]用于 [Enemy] 及其子类。
class_name EnemyStats
extends EntityStats

@export_group("怪物映射")
## 怪物唯一ID（来自 monster_base.xlsx）
@export var monster_id: int = 0
## 怪物等级（与 monster_id 组成联合索引）
@export var monster_level: int = 1
## 怪物对应场景路径（来自 monster_base.xlsx）
@export var enemy_scene_path: String = ""

@export_group("奖励")
## 击杀奖励金币（暂存，预留给商店系统）
@export var gold_reward: int = 5
## 击杀奖励经验（用于成长系统）
@export var exp_reward: int = 0
