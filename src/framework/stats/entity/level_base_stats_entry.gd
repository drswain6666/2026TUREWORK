## 单等级基础属性快照
class_name LevelBaseStatsEntry
extends Resource

@export var level: int = 1
## 该等级升到下一级所需经验（满级可填 0）
@export var required_exp: int = 0

@export_group("基础属性")
@export var max_health: float = 100.0
@export var speed: float = 0.0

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

@export_group("普攻射程（等级表）")
## 普攻射程点数：额外距离 = 该值 × 10 像素（叠加在普攻 [AbilityStats] 的 ability_range / tracking_range 上）。
## 全职业可配；固定非零值可用于「缩小技能表基础射程后」仍保持与旧版相同的实际距离（如近战补偿）。
@export var attack_range_points: float = 0.0

@export_group("弹药（等级表，玩家）")
## 弹匣容量（当前最大子弹）
@export var magazine_max: float = 0.0
## 备弹上限
@export var reserve_ammo_max: float = 0.0
## 换弹时长（秒）
@export var reload_time_seconds: float = 0.0
## 卡壳概率（0–1）：每发普攻扣弹前抽一次；中则本发不消耗并入卡壳等待
@export var jam_chance: float = 0.0
## 卡壳后未手动换弹时，倒计时结束自动换弹（秒）；表为 0 时运行时用默认 2s
@export var jam_auto_reload_delay_seconds: float = 0.0

@export_group("能量属性")
@export var energy_max: float = 0.0
@export var energy_current: float = 0.0
@export var energy_regen_per_second: float = 0.0

@export_group("体力属性")
@export var stamina_max: float = 0.0
@export var stamina_current: float = 0.0
@export var stamina_regen_per_second: float = 0.0

@export_group("生命恢复")
@export var health_regen_per_second: float = 0.0
