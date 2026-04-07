## 默认入包/飘字端口（duck type [code]world_item_pickup_port.gd[/code]，不继承以避免基类解析问题）。
class_name StandardWorldItemPickupPort
extends RefCounted

const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const GameDataScript = preload("res://src/core/runtime/game_data.gd")


func try_add_item(item_id: StringName, count: int) -> int:
	return InventoryRuntimeScript.add_item(item_id, count)


func resolve_item_display_name(item_id: StringName) -> String:
	var item_row: ItemData = GameDataScript.get_item_data(item_id)
	if item_row != null:
		return item_row.item_name
	return ""


func show_inventory_full_at(world_position: Vector2) -> void:
	FloatText.show_with_style(FloatTextStyleTypes.Id.INVENTORY_FULL, "当前物品栏已满", world_position)


func show_item_obtained(display_name: String, picked_count: int, world_position: Vector2) -> void:
	FloatText.show_item_pickup_obtained(display_name, picked_count, world_position)
