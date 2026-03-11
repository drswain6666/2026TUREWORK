## 技能上下文 (Ability Context)
##
## 封装技能执行时的上下文信息，包括施法者、技能引用和目标列表。
## [br]作为参数传递给所有 [AbilityComponent] 的 [method AbilityComponent.activate] 方法。
## [br][br]
## [b]核心属性：[/b]
## [br]• [member caster] - 施法者实体
## [br]• [member ability] - 技能引用
## [br]• [member targets] - 目标列表（可以是 Node2D 或 Vector2）
## [br][br]
## [b]注意：[/b]
## [br]继承自 [RefCounted]，无需手动管理内存。
class_name AbilityContext
extends RefCounted

## 施法者实体
var caster: Node

## 技能引用
var ability: Ability

## 目标列表（元素可以是 Node2D 或 Vector2）
var targets: Array[Variant] = []


## 初始化上下文
## [br][br]
## @param _caster 施法者实体
## @param _ability 技能引用
func _init(_caster: Node, _ability: Ability) -> void:
	self.caster = _caster
	self.ability = _ability


## 获取指定索引的目标位置
## [br]自动处理 Node2D（取 global_position）和 Vector2 两种类型。
## [br][br]
## @param idx 目标索引
## @return 目标位置，索引越界或类型不支持时返回 Vector2.INF
func get_target_position(idx: int = 0) -> Vector2:
	# 防御性检查：索引越界
	if idx < 0 or idx >= targets.size():
		push_warning("[AbilityContext] 目标索引越界: %d (targets.size=%d)" % [idx, targets.size()])
		return Vector2.INF
	
	var target: Variant = targets[idx]
	if target is Object and not is_instance_valid(target):
		push_warning("[AbilityContext] 目标实例已释放: idx=%d" % idx)
		return Vector2.INF
	
	if target is Node2D:
		if target.has_method("get_physics_position"):
			return target.get_physics_position()
		return target.global_position
	elif target is Vector2:
		return target
	else:
		push_warning("[AbilityContext] 不支持的目标类型: %s" % type_string(typeof(target)))
		return Vector2.INF


## 获取第一个目标（便捷方法）
## [br][br]
## @return 第一个目标，没有目标时返回 null
func get_target() -> Variant:
	if targets.is_empty():
		return null
	return targets[0]


## 获取第一个目标作为 Node2D
## [br][br]
## @return 第一个 Node2D 目标，没有或类型不匹配时返回 null
func get_target_node() -> Node2D:
	var target: Variant = get_target()
	if target is Object and not is_instance_valid(target):
		return null
	if target is Node2D:
		return target
	return null


## 检查是否有目标
func has_targets() -> bool:
	return not targets.is_empty()


## 获取目标数量
func get_target_count() -> int:
	return targets.size()
