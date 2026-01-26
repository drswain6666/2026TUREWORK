## 有限状态机 (Finite State Machine)
##
## 核心逻辑控制器，负责管理状态切换、生命周期维护以及分发更新指令。
## [br]自动收集子节点中的 [State] 节点作为可用状态。
class_name FiniteStateMachine
extends Node

## 初始状态（游戏启动时自动进入此状态）
@export var initial_state: State

## 状态切换时触发
signal state_changed(new_state_name: String, old_state_name: String)

## 当前激活的状态
var current_state: State

## 状态名称到状态节点的映射
var states: Dictionary = {}

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, Entity)

func _ready() -> void:
	for child in get_children():
		if child is State:
			states[child.name.to_lower()] = child
			child.fsm = self
			child.entity = entity
	
	if initial_state:
		change_state(initial_state.name)

func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)

func _unhandled_input(event: InputEvent) -> void:
	if current_state:
		current_state.handle_input(event)

func change_state(state_name: String) -> void:
	var new_state = states.get(state_name.to_lower())
	if not new_state:
		push_warning("状态不存在: " + state_name)
		return
	
	if current_state:
		current_state.exit()
	
	var old_state_name: String = "None"
	if current_state:
		old_state_name = str(current_state.name)
		
	current_state = new_state
	current_state.enter()
	
	# print("[%s] 状态切换: %s -> %s" % [entity.name if entity else "FSM", old_state_name, state_name])
	state_changed.emit(current_state.name.to_lower(), old_state_name.to_lower())
