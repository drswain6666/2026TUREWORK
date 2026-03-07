class_name EnemyAttackState
extends State

var _ability_controller: AbilityController = null
var _mover: MoverComponent = null

func enter() -> void:
	if not entity:
		return
	_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		return
	_mover = entity.get_component(MoverComponent) as MoverComponent
	if _mover:
		_mover.stop()
	
	# 触发攻击技能（默认使用配置的普攻）
	# 注意：朝向由技能内部的目标搜索组件自动同步
	_ability_controller.trigger_ability(_ability_controller.basic_attack)

func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return
	
	# 如果动作结束且不在攻击冷却，可以回到追击状态
	if not entity.is_acting:
		fsm.change_state("chase")
