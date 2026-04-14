## Buff 管理组件 (Buff Component)
##
## 挂载在 [Entity] 上，负责管理该实体的所有 Buff。
## [br]提供 Buff 的添加、移除、查询、驱散等功能。
## [br][br]
## [b]核心 API：[/b]
## [br]• [method apply_buff] - 应用 Buff
## [br]• [method remove_buff] - 移除 Buff
## [br]• [method has_buff] / [method get_buff] - 查询 Buff
## [br]• [method dispel] - 驱散 Buff
## [br][br]
## [b]信号：[/b]
## [br]• [signal buff_applied] - Buff 被应用
## [br]• [signal buff_removed] - Buff 被移除
## [br]• [signal buff_stacks_changed] - 层数变化
## [br]• [signal buff_refreshed] - 持续时间刷新
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## var buff_comp = target.get_component(BuffComponent)
## if buff_comp:
##     buff_comp.apply_buff(my_buff_data, caster)
##     
##     if buff_comp.has_buff(&"poison"):
##         var stacks = buff_comp.get_buff_stacks(&"poison")
## [/codeblock]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name BuffComponent
extends Node

## Buff 被应用时触发
signal buff_applied(buff_id: StringName, instance: BuffInstance)

## Buff 被移除时触发
signal buff_removed(buff_id: StringName)

## Buff 层数变化时触发
signal buff_stacks_changed(buff_id: StringName, stacks: int)

## Buff 刷新时触发
signal buff_refreshed(buff_id: StringName)

const DISPEL_ALL_TYPES: int = -1
const DISPEL_ALL_COUNT: int = -1

## 活跃的 Buff 实例
var _active_buffs: Dictionary = {}

## 独立计时 Buff 的计数器
var _independent_counter: int = 0

## 所属实体引用
var _owner: Node


func _ready() -> void:
	_owner = get_parent()
	set_process(false)


func _process(delta: float) -> void:
	_tick_buffs(delta)


# ========== 公共 API：应用与移除 ==========

## 应用 Buff。
## [br][br]
## @param buff_data Buff 配置数据
## @param source 来源实体（可为 null）
## @return 创建或更新的 BuffInstance
func apply_buff(buff_data: BuffData, source: Node = null) -> BuffInstance:
	if not buff_data or buff_data.buff_id.is_empty():
		push_warning("[BuffComponent] 无效的 BuffData")
		return null
	
	var buff_id := buff_data.buff_id
	
	if _active_buffs.has(buff_id):
		var existing: BuffInstance = _active_buffs[buff_id]
		var handled := existing.handle_reapply()
		
		if handled:
			if existing.current_stacks > 1:
				buff_stacks_changed.emit(buff_id, existing.current_stacks)
			else:
				buff_refreshed.emit(buff_id)
			return existing
		else:
			return _create_independent_instance(buff_data, source)
	
	return _create_new_instance(buff_data, source, buff_id)


## 移除指定 Buff。
## [br][br]
## @param buff_id Buff 唯一标识
func remove_buff(buff_id: StringName) -> void:
	if not _active_buffs.has(buff_id):
		return
	
	var instance: BuffInstance = _active_buffs[buff_id]
	instance.force_remove()
	_active_buffs.erase(buff_id)
	buff_removed.emit(buff_id)
	
	_check_process_state()


## 根据来源移除所有 Buff。
## [br][br]
## @param source 来源实体
func remove_buffs_by_source(source: Node) -> void:
	var to_remove: Array[StringName] = []
	
	for key in _active_buffs:
		var instance: BuffInstance = _active_buffs[key]
		if instance.source == source:
			to_remove.append(key)
	
	for buff_id in to_remove:
		remove_buff(buff_id)


## 驱散 Buff。
## [br][br]
## @param buff_type 要驱散的类型，DISPEL_ALL_TYPES 表示全部
## @param max_count 最多驱散数量，DISPEL_ALL_COUNT 表示全部
## @return 实际驱散的数量
func dispel(buff_type: int = DISPEL_ALL_TYPES, max_count: int = DISPEL_ALL_COUNT) -> int:
	var to_remove: Array[StringName] = []
	var count := 0
	
	for key in _active_buffs:
		if max_count > DISPEL_ALL_COUNT and count >= max_count:
			break
		
		var instance: BuffInstance = _active_buffs[key]
		var data := instance.buff_data
		
		if not data.is_dispellable:
			continue
		
		if buff_type > DISPEL_ALL_TYPES and data.buff_type != buff_type:
			continue
		
		to_remove.append(key)
		count += 1
	
	for buff_id in to_remove:
		remove_buff(buff_id)
	
	return count


## 清除所有 Buff
func clear_all() -> void:
	for key in _active_buffs.keys():
		var instance: BuffInstance = _active_buffs[key]
		instance.force_remove()
		buff_removed.emit(key)
	
	_active_buffs.clear()
	set_process(false)


# ========== 公共 API：查询 ==========

## 检查是否拥有指定 Buff
func has_buff(buff_id: StringName) -> bool:
	return _active_buffs.has(buff_id)


## 获取指定 Buff 实例
func get_buff(buff_id: StringName) -> BuffInstance:
	return _active_buffs.get(buff_id)


## 获取所有活跃的 Buff 实例
func get_all_buffs() -> Array:
	return _active_buffs.values()


## 获取指定 Buff 的堆叠层数
func get_buff_stacks(buff_id: StringName) -> int:
	var instance = _active_buffs.get(buff_id)
	return instance.current_stacks if instance else 0


## 获取指定类型的所有 Buff
func get_buffs_by_type(buff_type: BuffData.BuffType) -> Array:
	var result: Array = []
	for instance in _active_buffs.values():
		if instance.buff_data.buff_type == buff_type:
			result.append(instance)
	return result


## 获取活跃 Buff 数量
func get_buff_count() -> int:
	return _active_buffs.size()


# ========== 调试 ==========

## 打印所有活跃 Buff 的调试信息
func debug_print() -> String:
	var output := "BuffComponent (%d buffs):\n" % _active_buffs.size()
	for key in _active_buffs:
		var instance: BuffInstance = _active_buffs[key]
		output += "  - %s\n" % instance.get_debug_description()
	return output


# ========== 内部方法 ==========

func _create_new_instance(buff_data: BuffData, source: Node, key: StringName) -> BuffInstance:
	var instance := BuffInstance.new()
	instance.initialize(buff_data, _owner, source)
	
	# 连接信号：expired 使用 ONE_SHOT 因为只触发一次
	# stacks_changed 会多次触发，但 BuffInstance 是 RefCounted，
	# 从 _active_buffs 移除后会被 GC，信号连接自动清理
	instance.expired.connect(_on_buff_expired.bind(key), CONNECT_ONE_SHOT)
	instance.stacks_changed.connect(_on_stacks_changed.bind(key))
	
	_active_buffs[key] = instance
	set_process(true)
	
	buff_applied.emit(buff_data.buff_id, instance)
	
	# 显示 Buff 飘字效果
	_show_buff_float_text(buff_data)
	
	return instance


func _create_independent_instance(buff_data: BuffData, source: Node) -> BuffInstance:
	_independent_counter += 1
	var unique_key := StringName("%s_%d" % [buff_data.buff_id, _independent_counter])
	return _create_new_instance(buff_data, source, unique_key)


func _tick_buffs(delta: float) -> void:
	var expired_keys: Array[StringName] = []
	var expired_instances: Array[BuffInstance] = []
	
	for key in _active_buffs:
		var instance: BuffInstance = _active_buffs[key]
		instance.tick(delta)
		
		if instance.is_expired:
			expired_keys.append(key)
			expired_instances.append(instance)
	
	for i in range(expired_keys.size()):
		var key: StringName = expired_keys[i]
		var instance: BuffInstance = expired_instances[i]
		# tick / Buff 效果可能同步 remove_buff；或同 key 被替换为新实例，均不得误删。
		if not _active_buffs.has(key):
			continue
		if _active_buffs[key] != instance:
			continue
		instance.force_remove()  # 清理效果，防止内存泄漏
		_active_buffs.erase(key)
		buff_removed.emit(key)
	
	_check_process_state()


func _check_process_state() -> void:
	set_process(_active_buffs.size() > 0)


func _on_buff_expired(_buff_id: StringName) -> void:
	pass


func _on_stacks_changed(_old_stacks: int, new_stacks: int, buff_id: StringName) -> void:
	buff_stacks_changed.emit(buff_id, new_stacks)


## 显示 Buff 飘字效果
func _show_buff_float_text(buff_data: BuffData) -> void:
	# 检查是否启用飘字
	if not buff_data.show_float_text:
		return
	
	# 隐藏类型的 Buff 不显示飘字
	if buff_data.buff_type == BuffData.BuffType.HIDDEN:
		return
	
	# 玩家实体不显示减益飘字（状态由 Buff 条等 UI 表现）
	if buff_data.buff_type == BuffData.BuffType.DEBUFF and is_instance_valid(_owner) and _owner.is_in_group("character"):
		return
	
	# 获取实体位置
	if not is_instance_valid(_owner):
		return
	
	var spawn_pos: Vector2
	if _owner is Node2D:
		# 飘字位置：实体中心
		spawn_pos = (_owner as Node2D).global_position
	else:
		push_warning("[BuffComponent] Owner 不是 Node2D，无法获取位置")
		return
	
	# 获取飘字文本
	var text: String = buff_data.get_float_text()
	if text.is_empty():
		return
	
	# 使用自定义颜色或默认颜色
	if buff_data.has_custom_float_text_color():
		FloatText.show(text, spawn_pos, buff_data.float_text_color, buff_data.float_text_animation)
	else:
		FloatText.show_buff(text, spawn_pos, buff_data.buff_type, buff_data.float_text_animation)
