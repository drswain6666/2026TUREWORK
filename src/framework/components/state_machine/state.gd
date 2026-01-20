## 状态基类 (State Base)
## 逻辑单元基类，所有具体行为状态（如 Idle, Move, Attack）都必须继承自此类。
class_name State
extends Node

# 状态持有 FSM 引用
var fsm: FiniteStateMachine
# 状态持有 Entity 引用
var entity: Entity

func enter() -> void:
	pass

func exit() -> void:
	pass

func handle_input(_event: InputEvent) -> void:
	pass

func update(_delta: float) -> void:
	pass

func physics_update(_delta: float) -> void:
	pass
