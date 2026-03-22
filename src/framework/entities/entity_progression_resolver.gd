## 实体等级与经验表解析（无状态）
##
## 从 [EntityStats] 的 [member EntityStats.level_entries] 解析等级上下限与对应行，
## [br]供 [Entity] 成长初始化与升级计算使用。
class_name EntityProgressionResolver
extends RefCounted


static func get_level_entries(stats: EntityStats) -> Array[LevelBaseStatsEntry]:
	if stats == null or not ("level_entries" in stats):
		return []
	var entries_variant: Variant = stats.level_entries
	if typeof(entries_variant) != TYPE_ARRAY:
		return []
	var result: Array[LevelBaseStatsEntry] = []
	for item: Variant in entries_variant:
		var entry: LevelBaseStatsEntry = item as LevelBaseStatsEntry
		if entry:
			result.append(entry)
	return result


static func resolve_initial_level(entries: Array[LevelBaseStatsEntry]) -> int:
	var min_level: int = 1
	var has_positive_level: bool = false
	for entry: LevelBaseStatsEntry in entries:
		if entry == null or entry.level <= 0:
			continue
		if not has_positive_level:
			min_level = entry.level
			has_positive_level = true
		elif entry.level < min_level:
			min_level = entry.level
	if not has_positive_level:
		return 1
	return maxi(1, min_level)


static func resolve_max_level(entries: Array[LevelBaseStatsEntry]) -> int:
	var max_from_entries: int = 1
	for entry: LevelBaseStatsEntry in entries:
		if entry and entry.level > max_from_entries:
			max_from_entries = entry.level
	return max_from_entries


static func get_level_entry(stats: EntityStats, level: int) -> LevelBaseStatsEntry:
	var entries: Array[LevelBaseStatsEntry] = get_level_entries(stats)
	if entries.is_empty():
		return null
	var exact: LevelBaseStatsEntry = null
	var fallback: LevelBaseStatsEntry = null
	for entry: LevelBaseStatsEntry in entries:
		if entry.level == level:
			exact = entry
			break
		if entry.level <= level:
			if fallback == null or entry.level > fallback.level:
				fallback = entry
	if exact:
		return exact
	return fallback


## 当前等级升至下一级所需经验；已满级或找不到表行时返回 0。
## [br][param query_level] 一般为实体当前等级（查表用）。
static func get_required_exp(
	stats: EntityStats,
	query_level: int,
	entity_current_level: int,
	entity_max_level: int
) -> int:
	if entity_current_level >= entity_max_level:
		return 0
	var entry: LevelBaseStatsEntry = get_level_entry(stats, query_level)
	if entry == null:
		return 0
	return maxi(0, int(entry.required_exp))
