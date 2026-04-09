## Ability AI helpers.
##
## Keeps enemy auto-cast selection out of the generic cast runtime.
class_name AbilityAIRuntime
extends RefCounted

const EnemySkillSelectorScript = preload("res://src/framework/entities/enemy_ai/enemy_skill_selector.gd")


static func should_defer_enemy_skill_request(controller: AbilityController) -> bool:
	var active: Ability = controller._active_ability
	if active == null or not is_instance_valid(active):
		return false
	return active.is_casting


static func try_trigger_auto_skills(
	controller: AbilityController,
	preferred_targets: Array[Node] = []
) -> void:
	if controller.entity == null or not is_instance_valid(controller.entity):
		return
	if not controller.entity is Enemy:
		return
	if controller.entity.get("is_dead") != null and controller.entity.is_dead:
		return
	if should_defer_enemy_skill_request(controller):
		return

	var ability: Ability = EnemySkillSelectorScript.select_next_skill(controller, preferred_targets)
	if ability == null:
		return
	var context: AbilityContext = EnemySkillSelectorScript.build_enemy_auto_cast_context(
		controller,
		ability,
		preferred_targets
	)
	if not controller._validate_prefilled_targets_for_cast(ability, context):
		return
	var target_id: int = 0
	if not preferred_targets.is_empty() and preferred_targets[0] != null and is_instance_valid(preferred_targets[0]):
		target_id = preferred_targets[0].get_instance_id()
	var intent: CombatIntent = CombatIntent.cast_ability_by_instance(
		controller.entity.get_instance_id(),
		ability.get_instance_id(),
		CombatIntent.Source.AI,
		target_id
	)
	CombatInputGateway.submit_intent(intent)
