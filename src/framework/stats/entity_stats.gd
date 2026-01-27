## 实体属性资源 (Entity Stats)
##
## 定义游戏实体的基础数值属性。
## [br]作为 [Entity] 的数据资源，通过 .tres 文件配置。
## [br][br]
## [b]继承关系：[/b]
## [br]• [CharacterStats] - 角色专用属性
## [br]• [EnemyStats] - 敌人专用属性
class_name EntityStats
extends Resource

@export_group("基础属性")
## 最大生命值：实体的生命上限。
@export var max_health: float = 100.0
## 移动速度：实体的基础移动速度（像素/秒）。
@export var speed: float = 300.0

@export_group("战斗属性")
## 攻击力：影响技能和普攻伤害输出。
@export var attack_power: float = 10.0
## 防御力：减少受到的伤害。
@export var defense: float = 0.0
## 暴击率：0-1 之间的概率值（0.1 = 10%）。
@export var crit_rate: float = 0.0
## 暴击伤害倍率：默认 1.5 = 150%。
@export var crit_damage: float = 1.5

@export_group("视觉效果")
## 伤害数字颜色：当该实体受到伤害时，跳出的伤害数字颜色。
@export var damage_text_color: Color = Color.FIREBRICK
