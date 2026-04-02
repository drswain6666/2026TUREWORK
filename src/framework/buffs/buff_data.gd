## Buff 配置资源 (Buff Data Resource)
##
## 定义 Buff 的静态属性和效果列表。
## [br]这是"数据模具"，具体数值在 .tres 文件中配置。
## [br][br]
## [b]核心职责：[/b]
## [br]• 定义 Buff 的基本信息（ID、名称、图标）
## [br]• 配置生命周期参数（持续时间、堆叠行为）
## [br]• 组合多个 [BuffEffect] 实现复杂效果
## [br][br]
## [b]堆叠行为说明：[/b]
## [br]• REFRESH - 刷新持续时间，不增加层数
## [br]• EXTEND - 延长持续时间（累加）
## [br]• STACK - 增加层数并刷新时间
## [br]• INDEPENDENT - 多个实例独立计时
## [br]• DENY - 拒绝重复应用
## [br][br]
## [b]配置示例（盖伦被动）：[/b]
## [codeblock]
## buff_id: "perseverance"
## buff_name: "坚韧"
## buff_type: BUFF
## duration: -1.0          # 永久
## max_stacks: 1
## effects: [HealOverTimeEffect]
## [/codeblock]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name BuffData
extends Resource

## Buff 类型枚举
enum BuffType {
	BUFF,      ## 增益效果（绿色边框）
	DEBUFF,    ## 减益效果（红色边框）
	HIDDEN,    ## 隐藏效果（不在 UI 显示）
}

## 堆叠行为枚举
enum StackBehavior {
	REFRESH,     ## 刷新持续时间，不增加层数
	EXTEND,      ## 延长持续时间（累加）
	STACK,       ## 增加层数，刷新持续时间
	INDEPENDENT, ## 独立计时（多个实例并存）
	DENY,        ## 拒绝重复应用
}

# ========== 基础信息 ==========
@export_group("基础信息")

## 唯一标识符。
## [br]用于查询、去重、来源追踪。必须唯一。
@export var buff_id: StringName = &""

## 显示名称（UI显示）。
@export var buff_name: String = ""

## 描述文本（Tooltip）。
@export var description: String = ""

## UI 图标。
@export var icon: Texture2D

## UI 图标资源路径（数据表驱动，res://...）。
## [br]当 icon 未直接赋值时，可由运行时按该路径动态加载。
@export var icon_path: String = ""

## Buff 类型。
## [br]影响 UI 显示颜色和驱散逻辑。
@export var buff_type: BuffType = BuffType.BUFF


# ========== 生命周期 ==========
@export_group("生命周期")

## 持续时间（秒）。
## [br]-1 表示永久 Buff。
@export var duration: float = 5.0

## 最大堆叠层数。
@export var max_stacks: int = 1

## 堆叠行为。
## [br]决定重复应用时如何处理。
@export var stack_behavior: StackBehavior = StackBehavior.REFRESH

## 是否可被驱散。
@export var is_dispellable: bool = true


# ========== 效果列表 ==========
@export_group("效果列表")

## 效果列表（核心扩展点）。
## [br]每个 [BuffEffect] 子类实现具体的效果逻辑。
## [br]一个 Buff 可以组合多个效果。
@export var effects: Array[BuffEffect] = []


# ========== 表现层 ==========
@export_group("表现层")

## 特效场景（应用时生成）。
@export var vfx_scene: PackedScene

## 导表写入的 VFX 场景路径（`res://...tscn`）。
## [br]`.tres` 中 [member vfx_scene] 常为字符串，运行时未必映射为 [PackedScene]；[DurationVFXEffect] 会优先用本路径 [method ResourceLoader.load]。
@export var vfx_scene_path: String = ""

## 特效相对目标的偏移（同一 Buff 给不同角色可配不同偏移）。
@export var vfx_offset: Vector2 = Vector2.ZERO

## 特效缩放（同一 Buff 给不同角色可配不同大小）。
@export var vfx_scale: Vector2 = Vector2.ONE

## 应用时音效。
@export var sfx_apply: AudioStream

## 移除时音效。
@export var sfx_remove: AudioStream

## 是否显示飘字效果
@export var show_float_text: bool = true

## 飘字显示文本（留空使用 buff_name）
@export var float_text_content: String = ""

## 飘字动画名称（留空使用默认动画）
## [br]可选值: float_up_fade, bounce_up, scale_pop, shake_fade
@export var float_text_animation: String = ""

## 自定义飘字颜色（留空使用默认颜色）
@export var float_text_color: Color = Color(-1, -1, -1, -1)


## 解析持续型 Buff VFX 用的 [PackedScene]（与 [DurationVFXEffect] 一致）。
func resolve_duration_vfx_packed_scene() -> PackedScene:
	if vfx_scene != null:
		return vfx_scene
	var path: String = vfx_scene_path.strip_edges()
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		return null
	var loaded: Resource = load(path)
	return loaded as PackedScene


## 获取飘字显示文本
func get_float_text() -> String:
	if float_text_content.is_empty():
		return buff_name
	return float_text_content


## 是否有自定义飘字颜色
func has_custom_float_text_color() -> bool:
	return float_text_color.r >= 0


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
