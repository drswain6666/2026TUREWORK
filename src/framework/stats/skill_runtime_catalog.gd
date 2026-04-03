## Runtime skill catalog.
##
## Owns explicit skill entry references, slot bindings, and progression
## constants. Runtime data still lives in the referenced AbilityStats `.tres`
## resources.
class_name SkillRuntimeCatalog
extends Resource

@export var initial_skill_points: int = 1
@export var skill_points_per_level: int = 1
@export var upgrade_cost_constant: int = 1
@export var attribute_select_unlock_level: int = 0
@export var attribute_pool_db_path: String = "res://resources/luban_json/attribute_pool_db.json"
@export var skill_entries: Array = []
@export var slot_bindings: Array = []

