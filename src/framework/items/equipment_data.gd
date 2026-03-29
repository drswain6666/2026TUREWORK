## 装备扩展配置 (Equipment Data)
##
## 与 [ItemData]（item_type=EQUIPMENT）成对存在，通过相同 [member item_id] 关联。
class_name EquipmentData
extends Resource

enum EquipmentSlot {
	WEAPON,
	ARMOR,
	BOOTS,
	GLOVES,
	RING,
	NECKLACE,
	TRINKET,
}

@export var item_id: StringName = &""

@export_group("备注（不参与识别）")
## 与子表行对应的可读名称，**仅**供 Excel / 检视器阅读。
## [br]**不得**用于运行时逻辑；展示名以 [ItemData.item_name] 为准，唯一键以 [member item_id] 为准。
@export var item_name: String = ""

@export_group("装备")
@export var equipment_slot: EquipmentSlot = EquipmentSlot.WEAPON
@export var stat_modifiers: Array[StatModifier] = []
@export var passive_buff_ids: Array[StringName] = []
## 为 true 时：同 [member item_id] 在背包多格并存时，仅**最小格子序号**那一格施加 [member passive_buff_ids]；属性修饰器 [member stat_modifiers] 仍按**每格各算一套**叠加。为 false 时每格的被动也各自施加（同一 buff_id 是否叠加以 Buff 的堆叠行为为准）。
@export var inventory_stats_unique: bool = false
