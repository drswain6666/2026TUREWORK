## Buff 效果资源 (Buff Effect Resource)
## 定义一个完整的 Buff/Debuff 效果，包含多个属性修饰器和行为配置。
## 这是一个骨架预留接口，待后续扩展。
class_name BuffEffect
extends Resource

## 堆叠行为枚举
enum StackBehavior {
	## 刷新：重置持续时间，不增加层数
	REFRESH,
	## 堆叠：增加层数，持续时间独立计算
	STACK,
	## 忽略：已存在时不做任何处理
	IGNORE,
}

@export_group("Basic Info")
## Buff 唯一标识符（用于移除和查找）
@export var id: String = ""
## 显示名称
@export var display_name: String = ""
## 图标
@export var icon: Texture2D
## 描述文本
@export_multiline var description: String = ""

@export_group("Behavior")
## 持续时间（秒），-1 为永久
@export var duration: float = 5.0
## 是否为负面效果
@export var is_debuff: bool = false
## 堆叠行为
@export var stack_behavior: StackBehavior = StackBehavior.REFRESH
## 最大堆叠层数
@export var max_stacks: int = 1

@export_group("Modifiers")
## 该 Buff 包含的属性修饰器列表
@export var modifiers: Array = []


## 创建一个简单的 Buff（便捷工厂方法）
static func create_simple(
	p_id: String,
	p_stat_type: int,
	p_value: float,
	p_layer: int = 0,  # StatModifier.ModifyLayer.FLAT_ADD
	p_duration: float = 5.0
) -> BuffEffect:
	var buff := BuffEffect.new()
	buff.id = p_id
	buff.display_name = p_id
	buff.duration = p_duration
	
	var mod := StatModifier.create(p_stat_type, p_value, p_layer, p_id, p_duration)
	buff.modifiers.append(mod)
	
	return buff


## 应用 Buff 到实体
## 返回是否成功应用
func apply_to(entity: Node) -> bool:
	if not entity.has_method("add_modifier"):
		push_warning("BuffEffect: 目标实体不支持属性系统")
		return false
	
	for mod in modifiers:
		# 复制修饰器以避免共享状态
		var mod_copy := mod.duplicate() as StatModifier
		mod_copy.source_id = id
		mod_copy.duration = duration
		entity.add_modifier(mod_copy)
	
	return true


## 从实体移除 Buff
func remove_from(entity: Node) -> void:
	if entity.has_method("remove_modifier"):
		entity.remove_modifier(id)
