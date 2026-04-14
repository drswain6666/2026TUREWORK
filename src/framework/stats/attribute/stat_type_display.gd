## 根据 StatType + 修饰层 + 数值生成简短说明（无表内文案）
class_name StatTypeDisplay
extends RefCounted


static func format_stat_line(stat_type: StatType.Type, layer: StatModifier.ModifyLayer, value: float) -> String:
	var name_part: String = _stat_name(stat_type)
	var val_part: String = _format_value(stat_type, layer, value)
	return "%s %s" % [name_part, val_part]


static func _stat_name(stat_type: StatType.Type) -> String:
	match stat_type:
		StatType.Type.MAX_HEALTH:
			return "最大生命"
		StatType.Type.MAX_ENERGY:
			return "最大能量"
		StatType.Type.MOVE_SPEED:
			return "移动速度"
		StatType.Type.ATTACK_POWER:
			return "攻击力"
		StatType.Type.ATTACK_SPEED:
			return "攻击速度"
		StatType.Type.DEFENSE:
			return "防御"
		StatType.Type.CRIT_RATE:
			return "暴击率"
		StatType.Type.CRIT_DAMAGE:
			return "暴击伤害"
		StatType.Type.ENERGY_REGEN:
			return "能量回复"
		StatType.Type.ABILITY_RANGE_BONUS:
			return "技能范围加成"
		StatType.Type.HEALTH_REGEN:
			return "生命回复"
		StatType.Type.ATTACK_RANGE_POINTS:
			return "普攻射程点数"
		StatType.Type.MAGAZINE_MAX:
			return "弹匣容量"
		StatType.Type.RESERVE_AMMO_MAX:
			return "备弹上限"
		StatType.Type.RELOAD_TIME_SECONDS:
			return "换弹时间"
		StatType.Type.JAM_CHANCE:
			return "卡壳概率"
		StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS:
			return "卡壳自动换弹等待"
		_:
			return "属性"


static func _format_value(stat_type: StatType.Type, layer: StatModifier.ModifyLayer, value: float) -> String:
	var sign_prefix: String = "+" if value >= 0.0 else ""
	match layer:
		StatModifier.ModifyLayer.PERCENT_ADD, StatModifier.ModifyLayer.PERCENT_MULT:
			return "%s%.0f%%" % [sign_prefix, value * 100.0]
		_:
			if stat_type == StatType.Type.CRIT_RATE:
				return "%s%d%%" % [sign_prefix, int(round(abs(value) * 100.0))]
			if stat_type == StatType.Type.JAM_CHANCE:
				return "%s%d%%" % [sign_prefix, int(round(abs(value) * 100.0))]
			if stat_type == StatType.Type.CRIT_DAMAGE or stat_type == StatType.Type.ATTACK_SPEED:
				return "%s%.2f" % [sign_prefix, value]
			return "%s%d" % [sign_prefix, int(round(value))]
