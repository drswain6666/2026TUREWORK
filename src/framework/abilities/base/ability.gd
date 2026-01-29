## 技能基类 (Ability Base)
##
## 所有技能的基类，管理技能的冷却、组件和激活逻辑。
## [br]技能通过挂载 [AbilityComponent] 子节点来定义具体行为。
## [br][br]
## [b]核心职责：[/b]
## [br]• 管理技能冷却时间
## [br]• 提供 manifest_toggle 和 hitbox_toggle 供动画控制
## [br]• 激活所有子 [AbilityComponent] 组件
## [br][br]
## [b]使用方式：[/b]
## [br]1. 创建技能场景，根节点挂载此脚本
## [br]2. 添加 [AbilityStats] 资源配置数值
## [br]3. 添加所需的 [AbilityComponent] 子节点
## [br]4. 通过 [AbilityController] 管理和触发
class_name Ability
extends Node

## 技能数值配置资源
@export var stats: AbilityStats

## 表现控制开关：用于 AnimationPlayer 精确控制 Manifest 的生成与销毁
@export var manifest_toggle: bool = false:
	set(v):
		if manifest_toggle != v:
			manifest_toggle = v
			manifest_toggle_changed.emit(v)

## 伤害判定开关：用于 AnimationPlayer 精确控制 Hitbox 的开启与关闭
@export var hitbox_toggle: bool = false:
	set(v):
		if hitbox_toggle != v:
			hitbox_toggle = v
			hitbox_toggle_changed.emit(v)

signal manifest_toggle_changed(state: bool)
signal hitbox_toggle_changed(state: bool)
signal ability_hit(target: Node, context: AbilityContext) # 技能命中信号：用于命中时施加Buff等机制
signal ability_finished() # 技能结束信号：当技能持续时间结束时发出，用于延迟冷却时间

var current_cooldown: float
var _is_finished: bool = false # 标记技能是否已结束
var is_casting: bool = false # 标记技能是否正在施放中

## 获取该技能定义的范围组件
func get_range_component() -> AbilityRange:
	for child in get_children():
		if child is AbilityRange:
			return child
	return null

## 获取该技能定义的目标搜索组件
func get_target_searcher() -> AbilityTargetSearcher:
	for child in get_children():
		if child is AbilityTargetSearcher:
			return child
	return null

## 激活技能
## [br]创建 [AbilityContext] 并触发所有子组件的 [method AbilityComponent.activate]。
## [br][br]
## @param entity 释放技能的实体
func activate(entity: Node) -> void:
	# .new会自动调用_init函数
	var context = AbilityContext.new(entity, self)

	_activate_components(context)

func _activate_components(context: AbilityContext):
	# 重置结束标志
	_is_finished = false
	# 标记为正在施放
	is_casting = true
	
	# 优先执行目标搜索器，确保 context.targets 被填充
	var target_searcher = get_target_searcher()
	if target_searcher:
		target_searcher.activate(context)
	
	# 然后执行其他组件
	for child in get_children():
		if child is AbilityComponent and child != target_searcher:
			child.activate(context)

## 通知技能结束（由组件调用）
## [br]当技能的持续时间结束时，组件应调用此方法通知技能结束。
## [br]技能结束后会发出 [signal ability_finished] 信号，用于延迟冷却时间。
func finish() -> void:
	if not _is_finished:
		_is_finished = true
		is_casting = false # 清除施放状态
		ability_finished.emit()
