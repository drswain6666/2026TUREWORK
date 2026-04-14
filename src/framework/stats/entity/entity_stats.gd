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

@export_group("成长配置")
## 职业唯一标识符（用于读取对应成长配置）
@export var profession_id: StringName = &""
## 实体等级（默认1，用于初始化成长组件）
@export_storage var level: int = 1
## 每级配置列表（像关卡波次一样逐条展开）；配置后运行时优先使用此列表
@export var level_entries: Array[LevelBaseStatsEntry] = []

@export_group("基础属性（兼容回退，不在编辑器常用）")
## 最大生命值：实体的生命上限。
@export_storage var max_health: float = 100.0
## 移动速度：实体的基础移动速度（像素/秒）。
@export_storage var speed: float = 300.0

@export_group("战斗属性（兼容回退，不在编辑器常用）")
## 攻击力：影响技能和普攻伤害输出。
@export_storage var attack_power: float = 10.0
## 攻击速度：倍率，1.0 为正常攻速。（先屏蔽：get_stat 端统一返回 1.0，配置保留）
@export_storage var attack_speed: float = 1.0
## 防御力：减少受到的伤害。
@export_storage var defense: float = 0.0
## 暴击率：0-1 之间的概率值（0.1 = 10%）。
@export_storage var crit_rate: float = 0.0
## 暴击伤害倍率：默认 1.5 = 150%。
@export_storage var crit_damage: float = 1.5

@export_group("护盾属性（兼容回退，不在编辑器常用）")
## 基础护盾上限值。
@export_storage var shield_max: float = 0.0
## 基础护盾初始当前值（初始化时会 clamp 到 [0, shield_max]）。
@export_storage var shield_current: float = 0.0
## 基础护盾每秒恢复值。
@export_storage var shield_regen_per_second: float = 0.0
## 护盾未破碎时的恢复延迟（秒）。
@export_storage var shield_unbroken_recovery_delay: float = 0.0
## 护盾破碎后的恢复延迟（秒）。
@export_storage var shield_broken_recovery_delay: float = 0.0
## 护盾类型（预留，0=普通）。
@export_storage var shield_type: int = 0
## 护盾扣除优先级（数值越大优先级越高）。
@export_storage var shield_priority: int = 0

@export_group("能量属性（兼容回退，不在编辑器常用）")
## 基础能量上限值。
@export_storage var energy_max: float = 0.0
## 基础能量初始当前值（初始化时会 clamp 到 [0, energy_max]）。
@export_storage var energy_current: float = 0.0
## 基础能量每秒恢复值。
@export_storage var energy_regen_per_second: float = 0.0

@export_group("体力属性（玩家通用 F 技等）")
## 体力上限（与能量独立）。
@export_storage var stamina_max: float = 0.0
## 体力初始当前值。
@export_storage var stamina_current: float = 0.0
## 体力每秒恢复。
@export_storage var stamina_regen_per_second: float = 0.0

@export_group("生命恢复")
## 基础生命每秒恢复值（不含 Buff；最终值见 StatType.Type.HEALTH_REGEN）。
@export_storage var health_regen_per_second: float = 0.0

@export_group("普攻射程（与等级表同步）")
## 与当前等级 [LevelBaseStatsEntry.attack_range_points] 一致；运行时最终值见 StatType.Type.ATTACK_RANGE_POINTS
@export_storage var attack_range_points: float = 0.0

@export_group("弹药（与等级表同步，玩家）")
@export_storage var magazine_max: float = 0.0
@export_storage var reserve_ammo_max: float = 0.0
@export_storage var reload_time_seconds: float = 0.0
@export_storage var jam_chance: float = 0.0
@export_storage var jam_auto_reload_delay_seconds: float = 0.0

@export_group("护盾预留接口")
## 特殊效果键（预留，不参与当前逻辑）。
@export_storage var shield_special_effect_key: String = ""
## 护盾受击音效键（预留）。
@export_storage var shield_sfx_on_hit: String = ""
## 护盾破碎音效键（预留）。
@export_storage var shield_sfx_on_break: String = ""
## 护盾恢复音效键（预留）。
@export_storage var shield_sfx_on_recover: String = ""
