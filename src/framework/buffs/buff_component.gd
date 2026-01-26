## Buff 管理组件 (Buff Component)
## 挂载在 Entity 上，负责管理该实体的所有 Buff。
## 提供 Buff 的添加、移除、查询、驱散等功能。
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

## 活跃的 Buff 实例 { buff_id: BuffInstance }
## 对于 INDEPENDENT 类型，使用 { buff_id_序号: BuffInstance }
var _active_buffs: Dictionary = {}

## 独立计时 Buff 的计数器（用于生成唯一键）
var _independent_counter: int = 0

## 所属实体引用
var _owner: Node


func _ready() -> void:
	_owner = get_parent()
	set_process(false)  # 默认关闭，有 Buff 时再开启


func _process(delta: float) -> void:
	_tick_buffs(delta)


# ========== 公共 API：应用与移除 ==========

## 应用 Buff
## @param buff_data: Buff 配置数据
## @param source: 来源实体（可为 null）
## @return: 创建或更新的 BuffInstance
func apply_buff(buff_data: BuffData, source: Node = null) -> BuffInstance:
	if not buff_data or buff_data.buff_id.is_empty():
		push_warning("[BuffComponent] 无效的 BuffData")
		return null
	
	var buff_id := buff_data.buff_id
	
	# 检查是否已存在
	if _active_buffs.has(buff_id):
		var existing: BuffInstance = _active_buffs[buff_id]
		var handled := existing.handle_reapply()
		
		if handled:
			# 已处理（刷新/堆叠）
			if existing.current_stacks > 1:
				buff_stacks_changed.emit(buff_id, existing.current_stacks)
			else:
				buff_refreshed.emit(buff_id)
			return existing
		else:
			# INDEPENDENT 模式：创建新实例
			return _create_independent_instance(buff_data, source)
	
	# 创建新实例
	return _create_new_instance(buff_data, source, buff_id)


## 移除指定 Buff
## @param buff_id: Buff 唯一标识
func remove_buff(buff_id: StringName) -> void:
	if not _active_buffs.has(buff_id):
		return
	
	var instance: BuffInstance = _active_buffs[buff_id]
	instance.force_remove()
	_active_buffs.erase(buff_id)
	buff_removed.emit(buff_id)
	
	_check_process_state()


## 根据来源移除所有 Buff
## @param source: 来源实体
func remove_buffs_by_source(source: Node) -> void:
	var to_remove: Array[StringName] = []
	
	for key in _active_buffs:
		var instance: BuffInstance = _active_buffs[key]
		if instance.source == source:
			to_remove.append(key)
	
	for buff_id in to_remove:
		remove_buff(buff_id)


## 驱散 Buff
## @param buff_type: 要驱散的类型（BUFF/DEBUFF），-1 表示全部
## @param dispel_level: 驱散等级
## @param max_count: 最多驱散数量，-1 表示全部
## @return: 实际驱散的数量
func dispel(buff_type: int = -1, dispel_level: int = 0, max_count: int = -1) -> int:
	var to_remove: Array[StringName] = []
	var count := 0
	
	for key in _active_buffs:
		if max_count >= 0 and count >= max_count:
			break
		
		var instance: BuffInstance = _active_buffs[key]
		var data := instance.buff_data
		
		# 检查是否可驱散
		if not data.is_dispellable:
			continue
		
		# 检查驱散等级
		if data.dispel_level > dispel_level:
			continue
		
		# 检查类型
		if buff_type >= 0 and data.buff_type != buff_type:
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

## 创建新的 Buff 实例
func _create_new_instance(buff_data: BuffData, source: Node, key: StringName) -> BuffInstance:
	var instance := BuffInstance.new()
	instance.initialize(buff_data, _owner, source)
	
	# 监听过期信号
	instance.expired.connect(_on_buff_expired.bind(key))
	instance.stacks_changed.connect(_on_stacks_changed.bind(key))
	
	_active_buffs[key] = instance
	set_process(true)
	
	buff_applied.emit(buff_data.buff_id, instance)
	
	return instance


## 创建独立计时的 Buff 实例
func _create_independent_instance(buff_data: BuffData, source: Node) -> BuffInstance:
	_independent_counter += 1
	var unique_key := StringName("%s_%d" % [buff_data.buff_id, _independent_counter])
	return _create_new_instance(buff_data, source, unique_key)


## 每帧更新所有 Buff
func _tick_buffs(delta: float) -> void:
	# 收集过期的 Buff（避免在遍历时修改字典）
	var expired_keys: Array[StringName] = []
	
	for key in _active_buffs:
		var instance: BuffInstance = _active_buffs[key]
		instance.tick(delta)
		
		if instance.is_expired:
			expired_keys.append(key)
	
	# 移除过期的 Buff
	for key in expired_keys:
		_active_buffs.erase(key)
		buff_removed.emit(key)
	
	_check_process_state()


## 检查是否需要继续 process
func _check_process_state() -> void:
	set_process(_active_buffs.size() > 0)


## Buff 过期回调
func _on_buff_expired(buff_id: StringName) -> void:
	# 过期处理在 _tick_buffs 中统一进行
	pass


## 堆叠变化回调
func _on_stacks_changed(old_stacks: int, new_stacks: int, buff_id: StringName) -> void:
	buff_stacks_changed.emit(buff_id, new_stacks)
