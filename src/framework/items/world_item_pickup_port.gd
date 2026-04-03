## 世界掉落「入包 + 飘字」端口：由场景注入，便于单测替换实现，避免 [PlaySceneWorldItems] 硬编码多个 autoload。
## [br]默认实现脚本：[code]standard_world_item_pickup_port.gd[/code]。
class_name WorldItemPickupPort
extends RefCounted

## 尝试入包；返回未能入包的数量（与 [method InventoryRuntime.add_item] 语义一致）。
func try_add_item(_item_id: StringName, _count: int) -> int:
	push_warning("[WorldItemPickupPort] 请使用 standard_world_item_pickup_port 或注入子类")
	return _count


func resolve_item_display_name(_item_id: StringName) -> String:
	return ""


func show_inventory_full_at(_world_position: Vector2) -> void:
	pass


func show_item_obtained(_display_name: String, _picked_count: int, _world_position: Vector2) -> void:
	pass
