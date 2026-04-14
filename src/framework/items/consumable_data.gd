## 消耗品扩展配置 (Consumable Data)
##
## 当前仅药水：使用后对持有者施加 [member buff_id] 对应的 Buff。
class_name ConsumableData
extends Resource

enum ConsumableType {
	POTION,
	MAGAZINE,
}

@export var item_id: StringName = &""

@export_group("备注（不参与识别）")
## 与子表行对应的可读名称，**仅**供 Excel / 检视器阅读。
## [br]**不得**用于运行时逻辑；展示名以 [ItemData.item_name] 为准，唯一键以 [member item_id] 为准。
@export var item_name: String = ""

@export_group("消耗品")
@export var consumable_type: ConsumableType = ConsumableType.POTION
@export var use_cooldown: float = 0.0
## 使用瞬间回复的生命值（与 [member buff_id] 可并存；>0 时对持有者调用 [method Entity.heal]）。
@export var instant_heal_flat: float = 0.0
@export var buff_id: StringName = &""
## [ConsumableType.MAGAZINE] 时增加备弹数量
@export var reserve_ammo_add: int = 0
