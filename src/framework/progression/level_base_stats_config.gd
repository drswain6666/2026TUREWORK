## 职业等级-基础属性配置
class_name LevelBaseStatsConfig
extends Resource

@export var entries: Array[LevelBaseStatsEntry] = []


func get_entry(level: int) -> LevelBaseStatsEntry:
	if entries.is_empty():
		return null
	var matched: LevelBaseStatsEntry = null
	var highest_lower: LevelBaseStatsEntry = null
	for entry in entries:
		if entry == null:
			continue
		if entry.level == level:
			matched = entry
			break
		if entry.level <= level:
			if highest_lower == null or entry.level > highest_lower.level:
				highest_lower = entry
	if matched:
		return matched
	return highest_lower
