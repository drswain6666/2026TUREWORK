## 飘字样式注册表：策划可在编辑器中改 [member entries]；运行时缺条目会告警并跳过。
class_name FloatTextStyleCatalog
extends Resource

@export var entries: Array[FloatTextStyleEntry] = []


func get_entry(id: FloatTextStyleTypes.Id) -> FloatTextStyleEntry:
	for e: FloatTextStyleEntry in entries:
		if e != null and e.id == id:
			return e
	return null


## 内置默认表（与迁移前硬编码颜色一致）；[param entries] 为空时由 [FloatText] 加载后注入。
static func build_default_entries() -> Array[FloatTextStyleEntry]:
	var I := FloatTextStyleTypes.Id
	var S := FloatTextStyleTypes.SceneKind
	var E := FloatTextStyleEntry
	return [
		E.create(I.CAST_FAIL_NO_TARGET, S.GENERAL, "", Color.YELLOW),
		E.create(I.CAST_FAIL_OUT_OF_RANGE, S.GENERAL, "", Color.ORANGE),
		E.create(I.CAST_FAIL_ENERGY, S.GENERAL, "", Color.CORAL),
		E.create(I.CAST_FAIL_STAMINA, S.GENERAL, "", Color(0.95, 0.2, 0.22, 1.0)),
		E.create(I.CAST_FAIL_COOLDOWN, S.GENERAL, "", Color.WHITE),
		E.create(I.CAST_FAIL_SKILL_NOT_ACTIVATED, S.GENERAL, "", Color.LIGHT_YELLOW),
		E.create(I.CAST_FAIL_NO_AMMO, S.GENERAL, "", Color.WHITE, true, Color.RED),
		E.create(I.CAST_FAIL_NO_RESERVE_AMMO, S.GENERAL, "", Color.WHITE, true, Color.RED),
		E.create(I.CAST_FAIL_RELOADING, S.GENERAL, "", Color.WHITE),
		E.create(I.JAM_MALFUNCTION, S.GENERAL, "damage_pop", Color(1.0, 0.25, 0.22, 1.0), false, Color(0.35, 0.0, 0.0, 1.0)),
		E.create(I.COMBAT_UI_NEUTRAL, S.GENERAL, "", Color.WHITE),
		E.create(I.AMMO_RESERVE_ADD, S.GENERAL, "", Color(0.45, 1.0, 0.55, 1.0)),
		E.create(I.AMMO_RESERVE_FULL, S.GENERAL, "", Color.CORAL),
		E.create(I.INVENTORY_FULL, S.GENERAL, "", Color(1.0, 0.35, 0.35, 1.0)),
		E.create(I.ITEM_PICKUP, S.GENERAL, "item_pickup_pop", Color.WHITE, false, Color.RED, 26, false),
		E.create(I.BUFF_GAIN, S.GENERAL, "", Color.WHITE),
		E.create(I.DEBUFF_APPLY, S.GENERAL, "", Color(1.0, 0.4, 0.3, 1.0)),
		E.create(I.DAMAGE_NORMAL, S.DAMAGE, "damage_pop", Color.WHITE, false, Color.RED, 0, true),
		E.create(I.DAMAGE_CRIT, S.DAMAGE, "crit_damage_pop", Color(1.0, 0.38, 0.1, 1.0), false, Color(0.35, 0.05, 0.0, 1.0), 0, true),
		E.create(I.HEAL_NUMBER, S.HEAL, "heal_pop", Color(0.4, 1.0, 0.4, 1.0)),
		E.create(I.EXP_GAIN, S.EXP, "exp_gain_pop", Color.WHITE),
		E.create(I.LEVEL_UP, S.LEVEL_UP, "level_up_burst", Color.WHITE),
	]
