class_name EnemySkillPriorityProfile
extends Resource

const _ENTRY_SCRIPT: Script = preload("res://src/framework/entities/enemy_ai/enemy_skill_priority_entry.gd")

@export var monster_id: int = 0
## Untyped array keeps editor/script loading order predictable for custom resources.
@export var entries: Array = []


func get_sorted_entries() -> Array:
	var valid_entries: Array = []
	for item: Variant in entries:
		var entry: Resource = item as Resource
		if entry == null or entry.get_script() != _ENTRY_SCRIPT:
			continue
		valid_entries.append(entry)
	valid_entries.sort_custom(_sort_entries_by_priority_desc)
	return valid_entries


static func _sort_entries_by_priority_desc(a: EnemySkillPriorityEntry, b: EnemySkillPriorityEntry) -> bool:
	return a.priority > b.priority
