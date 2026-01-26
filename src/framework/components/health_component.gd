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
	
	current_health += amount
	healed.emit(amount)
	health_changed.emit(current_health, max_health)
