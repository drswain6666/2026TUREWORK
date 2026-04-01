## 敌人攻击状态
##
## 进入时触发一次普攻，动作结束后回到追击态。
class_name EnemyAttackState
extends State

## 组件缓存
var _ability_controller: AbilityController = null
var _mover: MoverComponent = null

## 进入攻击态：停下移动并触发普攻。
func enter() -> void:
	if not entity:
		return
	_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		return
	_mover = entity.get_component(MoverComponent) as MoverComponent
	if _mover:
		_mover.stop()
	
	var atk_target: Node2D = _ability_controller.get_basic_attack_target() as Node2D
	if atk_target:
		Enemy.face_toward_target(entity, atk_target)
	# 触发攻击技能（默认使用配置的普攻）；[Ability.activate] 内仍会再次对齐朝向
	_ability_controller.trigger_ability(_ability_controller.basic_attack)

## 攻击结束后切回追击。
func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return
	
	# 如果动作结束且不在攻击冷却，可以回到追击状态
	if not entity.is_acting:
		fsm.change_state("chase")
