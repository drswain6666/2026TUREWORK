extends Node

const BUFF_DB_PATH: String = "res://resources/config/buff_db.json"

const _BUFF_TYPE_MAP := {
	"BUFF": BuffData.BuffType.BUFF,
	"DEBUFF": BuffData.BuffType.DEBUFF,
	"HIDDEN": BuffData.BuffType.HIDDEN,
}

const _STACK_BEHAVIOR_MAP := {
	"REFRESH": BuffData.StackBehavior.REFRESH,
	"EXTEND": BuffData.StackBehavior.EXTEND,
	"STACK": BuffData.StackBehavior.STACK,
	"INDEPENDENT": BuffData.StackBehavior.INDEPENDENT,
	"DENY": BuffData.StackBehavior.DENY,
}

const _STAT_TYPE_MAP := {
	"MAX_HEALTH": StatType.Type.MAX_HEALTH,
	"CURRENT_HEALTH": StatType.Type.CURRENT_HEALTH,
	"MOVE_SPEED": StatType.Type.MOVE_SPEED,
	"ATTACK_POWER": StatType.Type.ATTACK_POWER,
	"ATTACK_SPEED": StatType.Type.ATTACK_SPEED,
	"DEFENSE": StatType.Type.DEFENSE,
	"CRIT_RATE": StatType.Type.CRIT_RATE,
	"CRIT_DAMAGE": StatType.Type.CRIT_DAMAGE,
	"ABILITY_RANGE_BONUS": StatType.Type.ABILITY_RANGE_BONUS,
}

var _buff_rows: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	_buff_rows.clear()
	if not FileAccess.file_exists(BUFF_DB_PATH):
		push_warning("[BuffRepository] buff_db.json 不存在: %s" % BUFF_DB_PATH)
		return

	var json_text := FileAccess.get_file_as_string(BUFF_DB_PATH)
	var parsed = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[BuffRepository] buff_db.json 顶层结构错误")
		return

	var root: Dictionary = parsed
	var buffs_variant = root.get("buffs", {})
	if typeof(buffs_variant) != TYPE_DICTIONARY:
		push_warning("[BuffRepository] buffs 节点不是 Dictionary")
		return

	var buffs_dict: Dictionary = buffs_variant
	for raw_key in buffs_dict.keys():
		var key_str := String(raw_key)
		var row_variant = buffs_dict[raw_key]
		if typeof(row_variant) != TYPE_DICTIONARY:
			push_warning("[BuffRepository] buff 行不是 Dictionary: %s" % key_str)
			continue
		_buff_rows[StringName(key_str)] = row_variant


func has_buff(buff_id: StringName) -> bool:
	return _buff_rows.has(buff_id)


func get_buff_data(buff_id: StringName) -> BuffData:
	var row_variant = _buff_rows.get(buff_id, null)
	if row_variant == null:
		return null
	if typeof(row_variant) != TYPE_DICTIONARY:
		return null
	return _build_buff_data(row_variant)


func _build_buff_data(row: Dictionary) -> BuffData:
	var buff_data := BuffData.new()
	buff_data.buff_id = StringName(row.get("buff_id", ""))
	buff_data.buff_name = String(row.get("buff_name", ""))
	buff_data.description = String(row.get("description", ""))
	buff_data.buff_type = _map_buff_type(String(row.get("buff_type", "BUFF")))
	buff_data.duration = float(row.get("duration", 0.0))
	buff_data.max_stacks = int(row.get("max_stacks", 1))
	buff_data.stack_behavior = _map_stack_behavior(String(row.get("stack_behavior", "REFRESH")))
	buff_data.is_dispellable = bool(row.get("is_dispellable", true))
	buff_data.show_float_text = bool(row.get("show_float_text", true))
	buff_data.float_text_content = String(row.get("float_text_content", ""))
	buff_data.float_text_animation = String(row.get("float_text_animation", ""))
	buff_data.float_text_color = _parse_color(row.get("float_text_color", ""))
	buff_data.vfx_scene = _safe_load_packed_scene(String(row.get("vfx_scene", "")))

	var vfx_offset_variant = row.get("vfx_offset", {})
	if typeof(vfx_offset_variant) == TYPE_DICTIONARY:
		var vfx_offset: Dictionary = vfx_offset_variant
		buff_data.vfx_offset = Vector2(float(vfx_offset.get("x", 0.0)), float(vfx_offset.get("y", 0.0)))

	var vfx_scale_variant = row.get("vfx_scale", {})
	if typeof(vfx_scale_variant) == TYPE_DICTIONARY:
		var vfx_scale: Dictionary = vfx_scale_variant
		buff_data.vfx_scale = Vector2(float(vfx_scale.get("x", 1.0)), float(vfx_scale.get("y", 1.0)))

	buff_data.sfx_apply = _safe_load_audio_stream(String(row.get("sfx_apply", "")))
	buff_data.sfx_remove = _safe_load_audio_stream(String(row.get("sfx_remove", "")))
	buff_data.effects = _build_effects(row.get("effects", []))
	return buff_data


func _build_effects(effects_variant) -> Array[BuffEffect]:
	var effects: Array[BuffEffect] = []
	if typeof(effects_variant) != TYPE_ARRAY:
		return effects

	var effects_arr: Array = effects_variant
	for item in effects_arr:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var effect_dict: Dictionary = item
		if not bool(effect_dict.get("enabled", true)):
			continue
		var effect := _build_effect(effect_dict)
		if effect:
			effects.append(effect)
	return effects


func _build_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect_type := String(effect_dict.get("effect_type", ""))
	match effect_type:
		"stat_modifier_effect":
			return _build_stat_modifier_effect(effect_dict)
		"damage_over_time_effect":
			return _build_damage_over_time_effect(effect_dict)
		"heal_over_time_effect":
			return _build_heal_over_time_effect(effect_dict)
		"consume_on_hit_effect":
			return ConsumeOnHitEffect.new()
		"weapon_glow_effect":
			return _build_weapon_glow_effect(effect_dict)
		"trail_effect":
			return _build_trail_effect(effect_dict)
		"duration_vfx_effect":
			return DurationVFXEffect.new()
		"silver_bolts_effect":
			return _build_silver_bolts_effect(effect_dict)
		"stacked_ring_visual_effect":
			return _build_stacked_ring_visual_effect(effect_dict)
		_:
			push_warning("[BuffRepository] 暂不支持 effect_type: %s" % effect_type)
			return null


func _build_stat_modifier_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect := StatModifierEffect.new()
	var params := _extract_params(effect_dict)
	var modifiers_variant = params.get("modifiers", null)
	if modifiers_variant == null or typeof(modifiers_variant) != TYPE_DICTIONARY:
		return effect

	var modifiers_obj: Dictionary = modifiers_variant
	var value_variant = modifiers_obj.get("value", [])
	if typeof(value_variant) != TYPE_ARRAY:
		return effect

	var raw_mods: Array = value_variant
	var mods: Array[StatModifier] = []
	for m in raw_mods:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var mod_row: Dictionary = m
		var mod := StatModifier.new()
		mod.stat_type = _map_stat_type(String(mod_row.get("stat_type", "")))
		mod.layer = _map_modify_layer(String(mod_row.get("layer", "FLAT_ADD")))
		mod.value = float(mod_row.get("value", 0.0))
		mods.append(mod)

	effect.modifiers = mods
	return effect


func _build_damage_over_time_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect := DamageOverTimeEffect.new()
	var params := _extract_params(effect_dict)
	effect.damage_per_tick = _param_float(params, "damage_per_tick", effect.damage_per_tick)
	effect.tick_interval = _param_float(params, "tick_interval", effect.tick_interval)
	effect.scale_with_stacks = _param_bool(params, "scale_with_stacks", effect.scale_with_stacks)
	return effect


func _build_heal_over_time_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect := HealOverTimeEffect.new()
	var params := _extract_params(effect_dict)
	effect.heal_per_tick = _param_float(params, "heal_per_tick", effect.heal_per_tick)
	effect.tick_interval = _param_float(params, "tick_interval", effect.tick_interval)
	effect.scale_with_stacks = _param_bool(params, "scale_with_stacks", effect.scale_with_stacks)
	return effect


func _build_weapon_glow_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect := WeaponGlowEffect.new()
	var params := _extract_params(effect_dict)
	effect.glow_color = _param_color(params, "glow_color", effect.glow_color)
	return effect


func _build_trail_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect := TrailEffect.new()
	var params := _extract_params(effect_dict)
	effect.ghost_interval = _param_float(params, "ghost_interval", effect.ghost_interval)
	effect.ghost_lifetime = _param_float(params, "ghost_lifetime", effect.ghost_lifetime)
	effect.ghost_color = _param_color(params, "ghost_color", effect.ghost_color)
	return effect


func _build_silver_bolts_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect := SilverBoltsEffect.new()
	var params := _extract_params(effect_dict)
	effect.trigger_stacks = _param_int(params, "trigger_stacks", effect.trigger_stacks)
	effect.damage_base = _param_float(params, "damage_base", effect.damage_base)
	effect.max_health_percent = _param_float(params, "max_health_percent", effect.max_health_percent)
	effect.min_damage = _param_float(params, "min_damage", effect.min_damage)
	return effect


func _build_stacked_ring_visual_effect(effect_dict: Dictionary) -> BuffEffect:
	var effect := StackedRingVisualEffect.new()
	var params := _extract_params(effect_dict)
	effect.base_scale = _param_float(params, "base_scale", effect.base_scale)
	effect.scale_increment = _param_float(params, "scale_increment", effect.scale_increment)
	effect.y_offset = _param_float(params, "y_offset", effect.y_offset)
	effect.ring_spacing = _param_float(params, "ring_spacing", effect.ring_spacing)
	effect.ring_color = _param_color(params, "ring_color", effect.ring_color)
	effect.perspective_ratio = _param_float(params, "perspective_ratio", effect.perspective_ratio)
	var ring_scene_path := _param_string(params, "ring_scene", "")
	if not ring_scene_path.is_empty():
		effect.ring_scene = _safe_load_packed_scene(ring_scene_path)
	return effect


func _extract_params(effect_dict: Dictionary) -> Dictionary:
	var params_variant = effect_dict.get("params", {})
	if typeof(params_variant) == TYPE_DICTIONARY:
		return params_variant
	return {}


func _raw_param(params: Dictionary, key: String):
	if not params.has(key):
		return null
	var entry = params[key]
	if typeof(entry) == TYPE_DICTIONARY:
		var obj: Dictionary = entry
		return obj.get("value", null)
	return entry


func _param_float(params: Dictionary, key: String, default_value: float) -> float:
	var value = _raw_param(params, key)
	if value == null:
		return default_value
	return float(value)


func _param_int(params: Dictionary, key: String, default_value: int) -> int:
	var value = _raw_param(params, key)
	if value == null:
		return default_value
	return int(value)


func _param_bool(params: Dictionary, key: String, default_value: bool) -> bool:
	var value = _raw_param(params, key)
	if value == null:
		return default_value
	if typeof(value) == TYPE_STRING:
		return String(value).to_lower() == "true"
	return bool(value)


func _param_string(params: Dictionary, key: String, default_value: String) -> String:
	var value = _raw_param(params, key)
	if value == null:
		return default_value
	return String(value)


func _param_color(params: Dictionary, key: String, default_value: Color) -> Color:
	var value = _raw_param(params, key)
	if value == null:
		return default_value
	if value is Color:
		return value
	if typeof(value) == TYPE_STRING:
		var color_text := String(value)
		if color_text.is_empty():
			return default_value
		return Color.from_string(color_text, default_value)
	return default_value


func _map_buff_type(type_name: String) -> BuffData.BuffType:
	if _BUFF_TYPE_MAP.has(type_name):
		return _BUFF_TYPE_MAP[type_name]
	return BuffData.BuffType.BUFF


func _map_stack_behavior(behavior_name: String) -> BuffData.StackBehavior:
	if _STACK_BEHAVIOR_MAP.has(behavior_name):
		return _STACK_BEHAVIOR_MAP[behavior_name]
	return BuffData.StackBehavior.REFRESH


func _map_stat_type(stat_name: String) -> int:
	if _STAT_TYPE_MAP.has(stat_name):
		return _STAT_TYPE_MAP[stat_name]
	return StatType.Type.MAX_HEALTH


func _map_modify_layer(layer_name: String) -> StatModifier.ModifyLayer:
	match layer_name:
		"FLAT_ADD":
			return StatModifier.ModifyLayer.FLAT_ADD
		"PERCENT_ADD":
			return StatModifier.ModifyLayer.PERCENT_ADD
		"PERCENT_MULT":
			return StatModifier.ModifyLayer.PERCENT_MULT
		"FINAL_ADD":
			return StatModifier.ModifyLayer.FINAL_ADD
		_:
			return StatModifier.ModifyLayer.FLAT_ADD


func _parse_color(raw_color) -> Color:
	if typeof(raw_color) != TYPE_STRING:
		return Color(-1, -1, -1, -1)
	var color_text := String(raw_color)
	if color_text.is_empty():
		return Color(-1, -1, -1, -1)
	return Color.from_string(color_text, Color(-1, -1, -1, -1))


func _safe_load_packed_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	var loaded = load(path)
	if loaded is PackedScene:
		return loaded
	push_warning("[BuffRepository] vfx_scene 路径无效: %s" % path)
	return null


func _safe_load_audio_stream(path: String) -> AudioStream:
	if path.is_empty():
		return null
	var loaded = load(path)
	if loaded is AudioStream:
		return loaded
	push_warning("[BuffRepository] 音频路径无效: %s" % path)
	return null
