## 敌人攻击状态
##
## 施放 [AbilityController] 上锁定的技能，施法轴结束后释放锁并回到追击。
class_name EnemyAttackState
extends State

const _EnemySkillAI = preload("res://src/framework/entities/enemy_ai/enemy_skill_ai_runtime.gd")

var _ability_controller: AbilityController = null
var _mover: MoverComponent = null


func enter() -> void:
	if not entity:
		return
	_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		return
	if _EnemySkillAI.get_locked_skill(_ability_controller) == null:
		fsm.change_state("chase")
		return
	if _ability_controller.should_defer_enemy_skill_request():
		fsm.change_state("chase")
		return
	_mover = entity.get_component(MoverComponent) as MoverComponent
	if _mover:
		_mover.stop()

	var atk_target: Node2D = _EnemySkillAI.get_target(_ability_controller)
	if atk_target == null or not is_instance_valid(atk_target):
		atk_target = _EnemySkillAI.get_probe_target(_ability_controller) as Node2D
	if atk_target and is_instance_valid(atk_target):
		Enemy.face_toward_target(entity, atk_target)

	_EnemySkillAI.trigger_locked_skill(_ability_controller, atk_target)


func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead:
		return

	if _ability_controller == null:
		_ability_controller = entity.get_component(AbilityController) as AbilityController

	var st: CombatActorState = _combat_state()
	if st != null and st.control_state == CombatActorState.ControlState.CAST_LOCKED:
		return
	if _EnemySkillAI.is_locked_cast_finished(_ability_controller):
		_EnemySkillAI.release_lock(_ability_controller)
		fsm.change_state("chase")


func _combat_state() -> CombatActorState:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return null
	return entity.get_combat_actor_state() as CombatActorState
