## 技能基础配置资源 (Ability Configuration Resource)
## 定义技能的基础数值（施法距离、冷却、消耗等），作为数据驱动架构的核心资源。
class_name AbilityStats
extends Resource

@export_group("Basic Info")
## 技能名称：在UI界面（技能栏、详情页）显示的名称。
@export var ability_name: String = "New Ability"
## 技能图标：在UI界面显示的图标资源。
@export var icon: Texture2D
## 技能描述：对技能效果的文字说明，支持多行文本。
@export_multiline var description: String = ""
## 是否为被动技能：被动技能不可主动释放，在UI上有特殊表现（图标变暗+显示"被动"标签）
@export var is_passive: bool = false

@export_group("Common Parameters")
## 冷却时间：技能释放后的基础冷却时间（秒）。
@export var cooldown: float = 1.0
## 魔法消耗：释放技能所需消耗的法力值/能量值。
@export var mana_cost: float = 0.0
## 追踪范围：传感器发现敌人的距离，决定了角色开始追踪/产生反应的半径。
@export var tracking_range: float = 300.0
## 攻击范围：统一定义技能的有效释放距离，决定了角色何时停下并开始施放技能。
@export var ability_range: float = 100.0

@export_group("Advanced Parameters")
## 用于存储特定组件需要的数值 (如：radius, damage, force)
## 键名应与组件所需的参数名保持一致
@export var parameters: Dictionary = {
	"damage": 10.0,
	"radius": 50.0,
	"speed": 100.0,
	"duration": 0.5
}
