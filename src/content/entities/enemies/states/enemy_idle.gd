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
	if _is_in_blocked_cooldown():
		return
	if _combat_command_type() == CombatCommand.Type.CAST_ABILITY:
		fsm.change_state("attack")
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


func _combat_command_type() -> int:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return CombatCommand.Type.NONE
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return CombatCommand.Type.NONE
	return st.current_command


func _is_in_blocked_cooldown() -> bool:
	if entity == null:
		return false
	if not entity.has_method("get_combat_blackboard"):
		return false
	var bb: CombatBlackboard = entity.get_combat_blackboard() as CombatBlackboard
	if bb == null:
		return false
	var until_msec: int = int(bb.blocked_until_msec)
	if until_msec <= 0:
		return false
	var now_msec: int = Time.get_ticks_msec()
	if now_msec >= until_msec:
		bb.clear_blocked_until_msec(CombatBlackboard.Writer.AI)
		return false
	return true
