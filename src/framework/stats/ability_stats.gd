## 技能基础配置资源 (Ability Configuration Resource)
## 定义技能的基础数值（施法距离、冷却、消耗等），作为数据驱动架构的核心资源。
class_name AbilityStats
extends Resource

@export_group("基础信息")
## 技能主ID：配置系统中的唯一标识（推荐数值ID字符串，如 20001）。
@export var skill_id: StringName = &""
## 技能名称：在UI界面（技能栏、详情页）显示的名称。
@export var ability_name: String = "New Ability"
## 技能图标：在UI界面显示的图标资源。
@export var icon: Texture2D
## 技能描述：对技能效果的文字说明，支持多行文本。
@export_multiline var description: String = ""
## 是否为被动技能：被动技能不可主动释放，在UI上有特殊表现（图标变暗+显示"被动"标签）
@export var is_passive: bool = false

@export_group("通用参数")
## 冷却时间：技能释放后的基础冷却时间（秒）。
@export var cooldown: float = 1.0
## 魔法消耗：释放技能所需消耗的法力值/能量值。
@export var mana_cost: float = 0.0
## 追踪范围：传感器发现敌人的距离，决定了角色开始追踪/产生反应的半径。
## [br][b]注意：[/b]此属性仅用于普攻技能，其他技能配置此值无效。
@export var tracking_range: float = 300.0
## 攻击范围：统一定义技能的有效释放距离，决定了角色何时停下并开始施放技能。
@export var ability_range: float = 100.0

@export_group("伤害配置")
## 伤害计算策略
## [br]定义技能造成伤害的计算方式（基础伤害、攻击力加成、目标已损失生命值等）。
## [br]如果为空，则使用 fallback 逻辑（从 parameters 读取或使用默认值）。
@export var damage_strategy: DamageCalculationStrategy

@export_group("高级参数")
## 用于存储特定组件需要的数值（可选参数，仅在使用对应组件时生效）
## [br][b]常用参数说明：[/b]
## [br]• `damage` / `base_damage`: 伤害值（旧版 DamageComponent、AbilityExecuteDamage 使用，已废弃）
## [br]• `radius` / `aoe_radius`: 范围半径（AbilityAOEDamage 使用）
## [br]• `speed`: 投射物速度（ProjectileManifest 使用）
## [br]• `duration`: 持续时间（AbilityAOEDamage 等持续效果使用）
## [br]• `attack_scaling`: 攻击力系数（旧版 DamageCalculator 使用，已废弃）
## [br]• `knockback_force`: 击退力度（KnockbackComponent 使用）
## [br][b]注意：[/b]这些默认值只是示例，不需要的参数可以删除或留空。
## [br]键名应与组件所需的参数名保持一致。
## [br][b]伤害相关参数已迁移到 damage_strategy，此处的 damage/base_damage 仅作为 fallback。[/b]
@export var parameters: Dictionary = {
	"damage": 10.0,
	"radius": 50.0,
	"speed": 100.0,
	"duration": 0.5
}
