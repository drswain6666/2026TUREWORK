## 敌人属性资源 (Enemy Stats)
##
## 继承自 [EntityStats]，定义敌人专用的属性配置。
## [br]用于 [Enemy] 及其子类。
class_name EnemyStats
extends EntityStats

## 移动形态：地面怪参与地形碰撞与常规寻路；飞行怪不碰撞地形（掩码不含 WORLD），通常不挂 PathfindingComponent。
enum MovementType {
	GROUND = 0,
	FLYING = 1,
}

@export_group("怪物映射")
## 怪物唯一ID（来自 monster_base.xlsx）
@export var monster_id: int = 0
## 敌人技能优先级 AI（由 `enemy_skill_priority.xlsx` 导表生成 `resources/stats/enemies/ai/{monster_id}_skill_priority.tres` 并同步到本资源）
@export var skill_priority_profile: EnemySkillPriorityProfile
## 怪物等级（与 monster_id 组成联合索引）
@export var monster_level: int = 1
## 怪物对应场景路径（来自 monster_base.xlsx）
@export var enemy_scene_path: String = ""
## 界面显示名（中文等，来自 monster_base.xlsx；可为空）
@export var monster_display_name: String = ""

@export_group("移动")
@export var movement_type: MovementType = MovementType.GROUND

@export_group("奖励")
## 击杀奖励经验（用于成长系统）
@export var exp_reward: int = 0
## 存活时贡献的地图感染度（场上求和）
@export var corruption_value: float = 0.0
