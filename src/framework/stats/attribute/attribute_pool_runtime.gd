## 属性池加权随机，产出 3 选 1 选项
class_name AttributePoolRuntime
extends RefCounted

const _POOL_ENTRY_SCRIPT: Script = preload("res://src/framework/stats/attribute/attribute_pool_entry.gd")
const _QUALITY_SCR: Script = preload("res://src/framework/stats/attribute/attribute_quality.gd")
const _OPTION_SCR: Script = preload("res://src/framework/stats/attribute/attribute_option.gd")
const _STAT_DISP_SCR: Script = preload("res://src/framework/stats/attribute/stat_type_display.gd")


static func filter_entries(character_id: StringName, entity_level: int, pool: Array) -> Array:
	return _filter_pool(character_id, entity_level, pool)


static func roll_options(
	character_id: StringName,
	entity_level: int,
	count: int,
	pool: Array,
	rng: RandomNumberGenerator = null
) -> Array:
	var gen: RandomNumberGenerator = rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()

	var filtered: Array = _filter_pool(character_id, entity_level, pool)
	if filtered.is_empty():
		return []

	var used_keys: Dictionary = {}
	var out: Array = []
	var attempts: int = 0
	const max_attempts: int = 200
	while out.size() < count and attempts < max_attempts:
		attempts += 1
		var pick = _weighted_pick(filtered, gen)
		if pick == null:
			break
		var key: String = "%d_%d" % [int(pick.stat_type), int(pick.modify_layer)]
		if used_keys.has(key):
			continue
		used_keys[key] = true
		var opt = _OPTION_SCR.new()
		opt.stat_type = pick.stat_type
		opt.modify_layer = pick.modify_layer
		opt.quality = pick.quality
		opt.value = pick.value
		opt.quality_name = _QUALITY_SCR.get_display_name_int(pick.quality)
		opt.display_color = _QUALITY_SCR.get_accent_color_int(pick.quality)
		opt.source_id = "attr_pick_%s_%d" % [String(pick.entry_id), gen.randi()]
		opt.stat_description = _STAT_DISP_SCR.format_stat_line(
			pick.stat_type, pick.modify_layer, pick.value
		)
		out.append(opt)
	return out


static func _filter_pool(character_id: StringName, entity_level: int, pool: Array) -> Array:
	var cid: String = String(character_id).strip_edges()
	var out: Array = []
	for e in pool:
		if e == null or not (e is Resource):
			continue
		if (e as Resource).get_script() != _POOL_ENTRY_SCRIPT:
			continue
		var row_char: String = String(e.character_id).strip_edges()
		if not row_char.is_empty() and row_char != cid:
			continue
		if entity_level < e.level_range_min:
			continue
		if e.level_range_max >= 0 and entity_level > e.level_range_max:
			continue
		if e.weight <= 0:
			continue
		out.append(e)
	return out


static func _weighted_pick(pool: Array, gen: RandomNumberGenerator):
	var total: int = 0
	for e in pool:
		total += maxi(0, e.weight)
	if total <= 0:
		return null
	var r: int = gen.randi_range(1, total)
	var acc: int = 0
	for e in pool:
		acc += maxi(0, e.weight)
		if r <= acc:
			return e
	return pool[pool.size() - 1]
