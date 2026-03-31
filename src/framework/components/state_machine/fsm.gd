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

## LOD：每 N 个物理帧才执行一次 [method State.physics_update]，中间累积 [member _lod_accum_delta] 一次传入。
var _lod_interval: int = 1
var _lod_counter: int = 0
var _lod_accum_delta: float = 0.0

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, Entity)

func _ready() -> void:
	# 当前项目状态逻辑仅走 physics_update，关闭空转 _process 链路。
	set_process(false)
	for child in get_children():
		if child is State:
			states[child.name.to_lower()] = child
			child.fsm = self
			child.entity = entity
	
	if initial_state:
		change_state(initial_state.name)


func set_lod_interval(n: int) -> void:
	_lod_interval = maxi(1, n)
	if _lod_interval <= 1:
		_lod_counter = 0
		_lod_accum_delta = 0.0


func _physics_process(delta: float) -> void:
	if not current_state:
		return
	if _lod_interval <= 1:
		current_state.physics_update(delta)
		return
	_lod_counter += 1
	_lod_accum_delta += delta
	if _lod_counter >= _lod_interval:
		_lod_counter = 0
		var ad: float = _lod_accum_delta
		_lod_accum_delta = 0.0
		current_state.physics_update(ad)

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

	_lod_counter = 0
	_lod_accum_delta = 0.0
	current_state = new_state
	current_state.enter()
	
	# print("[%s] 状态切换: %s -> %s" % [entity.name if entity else "FSM", old_state_name, state_name])
	state_changed.emit(current_state.name.to_lower(), old_state_name.to_lower())
