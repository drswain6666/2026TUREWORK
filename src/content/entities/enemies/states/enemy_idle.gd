class_name EnemyIdleState
extends State

var _ability_controller: AbilityController = null
var _mover: MoverComponent = null

func enter() -> void:
	if entity:
		entity.play_anim("idle")
		_mover = entity.get_component(MoverComponent) as MoverComponent
		if _mover:
			_mover.stop()
		_ability_controller = entity.get_component(AbilityController) as AbilityController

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
