## 生命组件 (Health Component)
##
## 负责管理实体的生命值逻辑。
## [br]包括数值增减、死亡判定及信号分发。
## [br][br]
## [b]核心职责：[/b]
## [br]• 管理当前/最大生命值
## [br]• 处理伤害和治疗
## [br]• 触发死亡判定
## [br][br]
## [b]信号：[/b]
## [br]• [signal health_changed] - 生命值变化时触发
## [br]• [signal damaged] - 受到伤害时触发
## [br]• [signal healed] - 治疗时触发
## [br]• [signal died] - 死亡时触发
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## var health = entity.get_component(HealthComponent)
## health.apply_damage(50.0)
## health.heal(20.0)
## if health.is_dead:
##     print("Entity is dead")
## [/codeblock]
## @tutorial(实体系统架构): res://学习报告/架构设计/实体系统架构.md
class_name HealthComponent
extends Node

## 生命值变化信号
signal health_changed(current: float, max_health: float)

## 受到伤害信号
signal damaged(amount: float)

## 治疗信号
signal healed(amount: float)

## 死亡信号
signal died

## 最大生命值
var max_health: float = 100

## 当前生命值（自动 clamp 到合法范围）
var current_health: float:
	set(value):
		current_health = clamp(value, 0, max_health)
	get:
		return current_health

## 是否已死亡
var is_dead: bool:
	get:
		return current_health <= 0


## 初始化生命值
func initialize(health_val: float) -> void:
	max_health = health_val
	current_health = health_val
	health_changed.emit(current_health, max_health)


## 受到伤害
func apply_damage(amount: float) -> void:
	if is_dead:
		return
	
	current_health -= amount
	damaged.emit(amount)
	health_changed.emit(current_health, max_health)
	
	if current_health <= 0:
		died.emit()


## 治疗
func heal(amount: float) -> void:
	if is_dead:
		return
	
	# 记录治疗前的生命值
	var health_before: float = current_health
	
	# 如果已经满血，不处理治疗
	if health_before >= max_health:
		return
	
	current_health += amount
	var actual_heal: float = current_health - health_before
	
	healed.emit(actual_heal)
	health_changed.emit(current_health, max_health)
	
	# 只有实际恢复了生命值时才显示恢复飘字
	if actual_heal > 0.0:
		_show_heal_float_text(actual_heal)


## 显示恢复飘字
func _show_heal_float_text(heal_amount: float) -> void:
	# 获取所属实体位置
	var owner_entity = get_parent()
	if not owner_entity or not (owner_entity is Node2D):
		return
	
	var spawn_pos: Vector2 = (owner_entity as Node2D).global_position
	
	# 格式化恢复数值（保留整数，带 + 号）
	var heal_text: String = "+%.0f" % heal_amount
	
	# 显示恢复飘字（使用绿色）
	FloatText.show_heal_text(heal_text, spawn_pos)
