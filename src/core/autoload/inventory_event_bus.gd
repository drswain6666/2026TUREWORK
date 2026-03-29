## 背包 / 物品域事件总线
##
## 与 [CombatEventBus]、[ProgressionEventBus]、[AudioEventBus] 等域总线并列，避免单文件信号无限膨胀。
## [br]发送方：[PlayerInventory]、[PlayerInputController] 等；消费者：UI、[PlaySceneWorldItems]。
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
