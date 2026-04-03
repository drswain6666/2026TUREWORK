## Ability controller session helpers.
##
## Owns match-scoped controller cleanup and lock bookkeeping so the controller
## stays a facade over smaller runtime modules.
class_name AbilitySessionRuntime
extends RefCounted

const AbilityCooldownRuntimeScript = preload("res://src/framework/abilities/base/ability_cooldown_runtime.gd")


static func on_owner_died(controller: AbilityController) -> void:
	clear_enemy_skill_lock(controller)
	invalidate_ability_target_cache(controller)
	controller._cancel_pending_approach_cast()
	AbilityCooldownRuntimeScript.on_owner_died(controller)


static func get_enemy_skill_lock(controller: AbilityController) -> Ability:
	return controller._enemy_skill_lock


static func set_enemy_skill_lock(controller: AbilityController, ability: Ability) -> void:
	controller._enemy_skill_lock = ability


static func clear_enemy_skill_lock(controller: AbilityController) -> void:
	controller._enemy_skill_lock = null


static func invalidate_ability_target_cache(controller: AbilityController) -> void:
	controller._ability_target_cache_physics_frame = -1
	controller._ability_target_cache.clear()
