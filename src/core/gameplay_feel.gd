## 玩法手感数值统一入口（薄门面）
##
## **规范**：凡战斗/关卡/世界交互中的「手感」距离、半径、尝试次数等，**必须**通过本类静态方法读取。
## 禁止在 `src/content/`、`src/ui/` 中直接调用 [method CharacterRepository.get_gameplay_pickup_range]、[method ItemRepository.get_world_drop_scatter_attempts] 等（仓库仅作数据加载与 [GameplayFeel] 的后端）。
## [br]数据仍来自 [CharacterRepository]、[ItemRepository] 所加载的 `.tres`（[GlobalGameplayConfig]、[WorldDropConfig]）；新增手感字段时同时扩展本类并更新 `.cursorrules`。
class_name GameplayFeel
extends RefCounted

const CharacterCatalogScript = preload("res://src/core/character_catalog.gd")
const ItemCatalogScript = preload("res://src/core/item_catalog.gd")


static func get_pickup_range() -> float:
	return CharacterCatalogScript.get_gameplay_pickup_range()


static func get_move_target_tolerance() -> float:
	return CharacterCatalogScript.get_gameplay_move_target_tolerance()


static func get_world_drop_scatter_attempts() -> int:
	return ItemCatalogScript.get_world_drop_scatter_attempts()


static func get_world_drop_radius_min() -> float:
	return ItemCatalogScript.get_world_drop_radius_min()


static func get_world_drop_radius_max() -> float:
	return ItemCatalogScript.get_world_drop_radius_max()


static func get_world_drop_clearance_radius() -> float:
	return ItemCatalogScript.get_world_drop_clearance_radius()
