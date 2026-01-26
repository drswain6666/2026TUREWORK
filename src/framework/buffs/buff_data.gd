## Buff 配置资源 (Buff Data Resource)
## 定义 Buff 的静态属性和效果列表。
## 这是"数据模具"，具体数值在 .tres 文件中配置。
class_name BuffData
extends Resource

## Buff 类型枚举
enum BuffType {
	BUFF,      ## 增益效果
	DEBUFF,    ## 减益效果
	HIDDEN,    ## 隐藏效果（不在 UI 显示）
}

## 堆叠行为枚举
enum StackBehavior {
	REFRESH,     ## 刷新持续时间，不增加层数
	EXTEND,      ## 延长持续时间
	STACK,       ## 增加层数，刷新持续时间
	INDEPENDENT, ## 独立计时（多个实例并存）
	DENY,        ## 拒绝重复应用
}

## 驱散等级枚举
enum DispelLevel {
	BASIC,   ## 基础驱散（普通净化）
	STRONG,  ## 强力驱散（终极技能）
	DEATH,   ## 死亡驱散（只有死亡能移除）
}


# ========== 基础信息 ==========
@export_group("Basic Info")
## 唯一标识符（用于查询、去重、来源追踪）
@export var buff_id: StringName = &""
## 显示名称
@export var buff_name: String = ""
## 描述文本
@export var description: String = ""
## UI 图标
@export var icon: Texture2D
## Buff 类型
@export var buff_type: BuffType = BuffType.BUFF


# ========== 生命周期 ==========
@export_group("Lifecycle")
## 持续时间（秒），-1 为永久
@export var duration: float = 5.0
## 最大堆叠层数
@export var max_stacks: int = 1
## 堆叠行为
@export var stack_behavior: StackBehavior = StackBehavior.REFRESH
## 是否可被驱散
@export var is_dispellable: bool = true
## 驱散等级（需要多强的驱散才能移除）
@export var dispel_level: DispelLevel = DispelLevel.BASIC


# ========== 效果列表 ==========
@export_group("Effects")
## 效果列表（核心扩展点）
## 每个 BuffEffect 子类实现具体的效果逻辑
@export var effects: Array[BuffEffect] = []


# ========== 表现层 ==========
@export_group("Visuals")
## 特效场景（应用时生成）
@export var vfx_scene: PackedScene
## 应用时音效
@export var sfx_apply: AudioStream
## 移除时音效
@export var sfx_remove: AudioStream


## 是否为永久 Buff
func is_permanent() -> bool:
	return duration < 0.0


## 是否为减益效果
func is_debuff() -> bool:
	return buff_type == BuffType.DEBUFF


## 获取调试描述
func get_debug_description() -> String:
	var type_str := "BUFF" if buff_type == BuffType.BUFF else "DEBUFF"
	return "[%s] %s (duration=%.1f, stacks=%d)" % [type_str, buff_id, duration, max_stacks]
