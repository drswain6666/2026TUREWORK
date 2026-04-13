## 敌人攻击状态
##
## 施放 [AbilityController] 上锁定的技能，施法轴结束后释放锁并回到追击。
class_name EnemyAttackState
extends State

const _EnemySkillAI = preload("res://src/framework/entities/enemy_ai/enemy_skill_ai_runtime.gd")
const _CAST_START_TIMEOUT_SECONDS: float = 0.2

var _ability_controller: AbilityController = null
var _mover: MoverComponent = null
var _locked_ability: Ability = null
var _cast_started: bool = false
var _cast_start_wait_elapsed: float = 0.0


func enter() -> void:
	if not entity:
		return
	_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		return
	_locked_ability = _EnemySkillAI.get_locked_skill(_ability_controller)
	_cast_started = false
	_cast_start_wait_elapsed = 0.0
	if _locked_ability == null:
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


func physics_update(delta: float) -> void:
	if not entity or entity.is_dead:
		return

	if _ability_controller == null:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		fsm.change_state("chase")
		return

	if _mover:
		# 攻击态内持续刹停，避免“上一帧 chase 速度残留”造成边走边出盒。
		_mover.stop()

	var st: CombatActorState = _combat_state()
	if st != null and st.control_state == CombatActorState.ControlState.CAST_LOCKED:
		_cast_started = true

	if _locked_ability == null or not is_instance_valid(_locked_ability):
		_locked_ability = _EnemySkillAI.get_locked_skill(_ability_controller)
	if _locked_ability != null and _locked_ability.is_casting:
		_cast_started = true

	if not _cast_started:
		_cast_start_wait_elapsed += delta
		if _cast_start_wait_elapsed < _CAST_START_TIMEOUT_SECONDS:
			return
		# 超时仍未真正开施法：视为此次起手失败，解锁后回追击重试。
		_EnemySkillAI.release_lock(_ability_controller)
		fsm.change_state("chase")
		return

	if _EnemySkillAI.is_locked_cast_finished(_ability_controller) and not entity.is_acting:
		_EnemySkillAI.release_lock(_ability_controller)
		fsm.change_state("chase")


func _combat_state() -> CombatActorState:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return null
	return entity.get_combat_actor_state() as CombatActorState
