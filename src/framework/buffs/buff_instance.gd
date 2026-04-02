## Buff 运行时实例 (Buff Instance)
##
## 管理单个 Buff 的生命周期、堆叠状态、效果执行。
## [br]每个实体上的每个活跃 Buff 对应一个 BuffInstance。
## [br][br]
## [b]核心职责：[/b]
## [br]• 管理 Buff 的持续时间
## [br]• 处理堆叠层数变化
## [br]• 驱动效果的生命周期方法
## [br][br]
## [b]生命周期：[/b]
## [codeblock]
## 1. BuffComponent.apply_buff() 创建实例
## 2. initialize() 初始化并应用效果
## 3. tick() 每帧更新效果和计时
## 4. 时间耗尽或 force_remove() 移除效果
## 5. expired 信号触发，实例被清理
## [/codeblock]
## [br]
## [b]重要说明：[/b]
## [br]• 效果列表使用 [method Resource.duplicate] 隔离实例状态
## [br]• 避免多个 Buff 共享效果导致的状态混乱
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name BuffInstance
extends RefCounted

## Buff 过期信号
signal expired

## 堆叠层数变化信号
signal stacks_changed(old_stacks: int, new_stacks: int)

## Buff 配置数据引用
var buff_data: BuffData

## 来源实体
var source: Node

## 目标实体
var target: Node

## 当前堆叠层数
var current_stacks: int = 1

## 剩余持续时间
var remaining_time: float = 0.0

## 是否为永久 Buff
var is_permanent: bool = false

## 是否已过期（等待移除）
var is_expired: bool = false

## 效果执行上下文
var _context: BuffContext

## 效果实例列表（从 buff_data.effects 复制）
var _effects: Array[BuffEffect] = []


## 初始化 Buff 实例
func initialize(data: BuffData, p_target: Node, p_source: Node = null) -> void:
	buff_data = data
	target = p_target
	source = p_source
	remaining_time = data.duration
	is_permanent = data.is_permanent()
	current_stacks = 1
	
	_context = BuffContext.create(target, source, self, buff_data)
	
	# 复制效果列表（确保实例隔离）
	_effects.clear()
	for effect in data.effects:
		if effect:
			_effects.append(effect.duplicate())
	
	_apply_effects()


## 尝试增加堆叠层数
func try_add_stack() -> bool:
	if current_stacks >= buff_data.max_stacks:
		return false
	
	var old_stacks := current_stacks
	current_stacks += 1
	
	_notify_stack_changed(old_stacks, current_stacks)
	stacks_changed.emit(old_stacks, current_stacks)
	
	return true


## 刷新持续时间
func refresh(new_duration: float = -1.0) -> void:
	if is_permanent:
		return
	
	if new_duration > 0:
		remaining_time = new_duration
	else:
		remaining_time = buff_data.duration


## 延长持续时间
func extend(extend_time: float) -> void:
	if is_permanent:
		return
	remaining_time += extend_time


## 根据堆叠行为处理重复应用
func handle_reapply() -> bool:
	match buff_data.stack_behavior:
		BuffData.StackBehavior.REFRESH:
			refresh()
			# 先移除再应用，避免 DurationVFX 等重复挂载节点；DoT 计时器也会按 apply 重置。
			_remove_effects()
			_apply_effects()
			return true
		BuffData.StackBehavior.EXTEND:
			extend(buff_data.duration)
			return true
		BuffData.StackBehavior.STACK:
			try_add_stack()
			refresh()
			return true
		BuffData.StackBehavior.INDEPENDENT:
			return false
		BuffData.StackBehavior.DENY:
			return true
	return true


## 每帧更新
func tick(delta: float) -> void:
	if is_expired:
		return
	
	for effect in _effects:
		if effect:
			effect.tick(_context, delta)
	
	if not is_permanent:
		remaining_time -= delta
		if remaining_time <= 0:
			_expire()


## 强制移除
func force_remove() -> void:
	if is_expired:
		return
	_remove_effects()
	is_expired = true


## 获取 Buff ID
func get_buff_id() -> StringName:
	return buff_data.buff_id if buff_data else &""


## 获取调试描述
func get_debug_description() -> String:
	var time_str := "permanent" if is_permanent else "%.1fs" % remaining_time
	return "[%s] stacks=%d/%d, time=%s" % [
		get_buff_id(),
		current_stacks,
		buff_data.max_stacks if buff_data else 1,
		time_str
	]


func _apply_effects() -> void:
	for effect in _effects:
		if effect:
			effect.apply(_context)


func _remove_effects() -> void:
	for effect in _effects:
		if effect:
			effect.remove(_context)


func _notify_stack_changed(old_stacks: int, new_stacks: int) -> void:
	for effect in _effects:
		if effect:
			effect.on_stack_changed(_context, old_stacks, new_stacks)


func _expire() -> void:
	if is_expired:
		return
	
	_remove_effects()
	is_expired = true
	expired.emit()
