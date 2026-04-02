@tool
extends EditorInspectorPlugin

## 与 [AbilityStats] 中「通用参数」分组字段一致；仅改检视器行标题，序列化键仍为英文。

const _ABILITY_STATS_SCRIPT: Script = preload("res://src/framework/abilities/ability_stats.gd")

const _CN_LABELS: Dictionary = {
	"cooldown": "冷却时间（秒）",
	"windup_duration": "前摇时长（秒）",
	"active_duration": "生效/伤害时长（秒）",
	"recovery_duration": "后摇时长（秒）",
	"can_move_during_recovery": "后摇期间可移动",
	"energy_cost": "能量消耗",
	"sustained_energy_drain_per_second": "持续技每秒耗能",
	"sustained_energy_drain_per_basic_attack": "持续技每次普攻额外耗能",
	"tracking_range": "追踪范围",
	"ability_range": "施法距离",
	"range_authority": "射程语义（cast=表定 / hitbox=触发盒）",
}


func _can_handle(object: Object) -> bool:
	return object != null and object.get_script() == _ABILITY_STATS_SCRIPT


func _parse_property(
	object: Object,
	type: Variant.Type,
	name: String,
	hint_type: PropertyHint,
	hint_string: String,
	usage_flags: PropertyUsageFlags,
	wide: bool
) -> bool:
	if not _CN_LABELS.has(name):
		return false
	var editor: EditorProperty = EditorInspector.instantiate_property_editor(
		object,
		type,
		name,
		hint_type,
		hint_string,
		int(usage_flags),
		wide
	)
	if editor == null:
		return false
	add_property_editor(name, editor, false, String(_CN_LABELS[name]))
	return true
