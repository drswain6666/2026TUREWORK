## 飘字语义样式 ID 与场景预设（注册表键；配色集中在 [FloatTextStyleCatalog]）。
class_name FloatTextStyleTypes
extends RefCounted

enum Id {
	## 施法失败：缺目标类提示（黄）
	CAST_FAIL_NO_TARGET,
	## 施法失败：超出范围
	CAST_FAIL_OUT_OF_RANGE,
	## 施法失败：能量不足
	CAST_FAIL_ENERGY,
	## 施法失败：体力不足
	CAST_FAIL_STAMINA,
	## 施法失败：冷却中
	CAST_FAIL_COOLDOWN,
	## 施法失败：技能未激活
	CAST_FAIL_SKILL_NOT_ACTIVATED,
	## 施法失败：弹药不足（白字 + 描边）
	CAST_FAIL_NO_AMMO,
	## 施法失败：备弹不足（白字 + 描边）
	CAST_FAIL_NO_RESERVE_AMMO,
	## 施法失败：换弹中
	CAST_FAIL_RELOADING,
	## 武器卡壳提示（红）
	JAM_MALFUNCTION,
	## 战斗 UI 中性提示（白），如持续技开关、换弹文案
	COMBAT_UI_NEUTRAL,
	## 备弹增加
	AMMO_RESERVE_ADD,
	## 备弹已满
	AMMO_RESERVE_FULL,
	## 物品栏已满
	INVENTORY_FULL,
	## 地面拾取入包（物品名 x 数量）
	ITEM_PICKUP,
	## Buff 增益飘字
	BUFF_GAIN,
	## Debuff 飘字（非玩家实体）
	DEBUFF_APPLY,
	## 普通伤害数字
	DAMAGE_NORMAL,
	## 暴击伤害数字（橙红、强打击感动画）
	DAMAGE_CRIT,
	## 治疗数字
	HEAL_NUMBER,
	## 经验获得
	EXP_GAIN,
	## 升级
	LEVEL_UP,
}

enum SceneKind {
	## [float_text_instance.tscn]
	GENERAL,
	## [damage_text_instance.tscn]
	DAMAGE,
	## [heal_text_instance.tscn]
	HEAL,
	## [exp_text_instance.tscn]
	EXP,
	## [level_up_text_instance.tscn]
	LEVEL_UP,
}
