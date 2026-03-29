## 物品基础配置 (Item Data)
##
## 描述物品的通用展示与堆叠规则；具体装备/道具数值见 [EquipmentData]、[ConsumableData]。
class_name ItemData
extends Resource

enum ItemType {
	EQUIPMENT,
	CONSUMABLE,
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY,
}

@export_group("基础信息")
@export var item_id: StringName = &""
@export var item_name: String = ""
@export var description: String = ""
@export var icon: Texture2D
@export var icon_path: String = ""
@export var item_type: ItemType = ItemType.CONSUMABLE
@export var rarity: Rarity = Rarity.COMMON

@export_group("堆叠")
@export var is_stackable: bool = false
@export var max_stack: int = 1
