## 敌人待机状态
##
## 探测目标且存在可施放的优先级技能时锁定技能并切入追击态。
class_name EnemyIdleState
extends State

const _EnemySkillAI = preload("res://src/framework/entities/enemy_ai/enemy_skill_ai_runtime.gd")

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
	if not entity or entity.is_dead:
		return

	if _ability_controller == null:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		return

	var probe: Node = _EnemySkillAI.get_probe_target(_ability_controller)
	if probe == null or not is_instance_valid(probe):
		return

	if _EnemySkillAI.select_and_lock(_ability_controller, [probe]) == null:
		return

	fsm.change_state("chase")
