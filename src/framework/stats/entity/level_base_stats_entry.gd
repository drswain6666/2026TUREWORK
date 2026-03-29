## 单等级基础属性快照
class_name LevelBaseStatsEntry
extends Resource

@export var level: int = 1
## 该等级升到下一级所需经验（满级可填 0）
@export var required_exp: int = 0

@export_group("基础属性")
@export var max_health: float = 100.0
@export var speed: float = 300.0

@export_group("战斗属性")
@export var attack_power: float = 10.0
@export var attack_speed: float = 1.0
@export var defense: float = 0.0
@export var crit_rate: float = 0.0
@export var crit_damage: float = 1.5

@export_group("护盾属性")
@export var shield_max: float = 0.0
@export var shield_current: float = 0.0
@export var shield_regen_per_second: float = 0.0
@export var shield_unbroken_recovery_delay: float = 0.0
@export var shield_broken_recovery_delay: float = 0.0
@export var shield_type: int = 0
@export var shield_priority: int = 0

@export_group("能量属性")
@export var energy_max: float = 0.0
@export var energy_current: float = 0.0
@export var energy_regen_per_second: float = 0.0

@export_group("生命恢复")
@export var health_regen_per_second: float = 0.0
