## 背包 / 物品域事件总线
##
## 与 [CombatEventBus]、[ProgressionEventBus]、[AudioEventBus] 等域总线并列，避免单文件信号无限膨胀。
## [br]发送方：[InventoryRuntime]、[PlayerInputController] 等；消费者：UI、[PlaySceneWorldItems]。
extends Node

## 背包任意变化（增删、移动、使用）
@warning_ignore("unused_signal")
signal player_inventory_changed()
## 仅冷却时间变化（节流后发出，供 UI 刷新）
@warning_ignore("unused_signal")
signal player_inventory_cooldown_tick()
## 物品进入背包（含堆叠增量）
@warning_ignore("unused_signal")
signal player_item_added(item_id: StringName, count: int, slot_index: int)
## 主动使用物品成功（当前为药水）
@warning_ignore("unused_signal")
signal player_item_used(item_id: StringName, slot_index: int)
## 物品被丢弃到场景（世界坐标由 UI 换算）
@warning_ignore("unused_signal")
signal player_item_dropped(item_id: StringName, count: int, world_position: Vector2)
## 请求拾取地面掉落物（由 [PlayerInputController] 发出，[PlaySceneWorldItems] 调度）
@warning_ignore("unused_signal")
signal player_item_pickup_requested(item_id: StringName, count: int, source: Node2D)


func emit_player_inventory_changed() -> void:
	player_inventory_changed.emit()


func emit_player_inventory_cooldown_tick() -> void:
	player_inventory_cooldown_tick.emit()


func emit_player_item_added(item_id: StringName, count: int, slot_index: int) -> void:
	if item_id.is_empty() or count <= 0 or slot_index < 0:
		push_warning("[InventoryEventBus] player_item_added ignored: invalid payload")
		return
	player_item_added.emit(item_id, count, slot_index)


func emit_player_item_used(item_id: StringName, slot_index: int) -> void:
	if item_id.is_empty() or slot_index < 0:
		push_warning("[InventoryEventBus] player_item_used ignored: invalid payload")
		return
	player_item_used.emit(item_id, slot_index)


func emit_player_item_dropped(item_id: StringName, count: int, world_position: Vector2) -> void:
	if item_id.is_empty() or count <= 0:
		push_warning("[InventoryEventBus] player_item_dropped ignored: invalid payload")
		return
	player_item_dropped.emit(item_id, count, world_position)


func emit_player_item_pickup_requested(item_id: StringName, count: int, source: Node2D) -> void:
	if item_id.is_empty() or count <= 0 or source == null:
		push_warning("[InventoryEventBus] player_item_pickup_requested ignored: invalid payload")
		return
	player_item_pickup_requested.emit(item_id, count, source)
