## 敌人待机状态
##
## 保持静止并持续查询普攻目标；检测到有效目标后切换到追击态。
class_name EnemyIdleState
extends State

## 组件缓存
var _ability_controller: AbilityController = null
var _mover: MoverComponent = null

## 进入待机时停止移动并缓存能力控制器。
func enter() -> void:
	if entity:
		entity.play_anim("idle")
		_mover = entity.get_component(MoverComponent) as MoverComponent
		if _mover:
			_mover.stop()
		_ability_controller = entity.get_component(AbilityController) as AbilityController

## 待机循环：当存在可攻击目标时进入追击。
func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return

	if _ability_controller == null:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		return

	# 通过 AbilityController 获取普攻的首选目标
	# 这会自动调用 Ability 里的 TargetNearest/TargetSearcher 组件
	var target: Node = _ability_controller.get_basic_attack_target()
	if target and is_instance_valid(target):
		fsm.change_state("chase")
