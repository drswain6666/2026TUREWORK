# Inventory Use Chain Gate Checklist

## Scenario A: Click Use Request Path
- Put a consumable item into hotbar slot.
- Click the slot without dragging.
- Expect request path:
  - `InventoryUI -> InventoryEventBus.player_item_use_requested`
  - `InventoryGateway -> InventoryIntent -> InventoryArbiter -> InventoryCommand -> InventoryCommandExecutor`
  - `InventoryRuntime.try_use_slot`
- Verify item count/cooldown updates and `player_item_used` event is emitted.

## Scenario B: Hotkey Use Request Path
- Bind/use number key for hotbar slot with consumable.
- Press the key.
- Verify it follows the same request chain as Scenario A.

## Scenario C: Reject Path
- Trigger request on empty slot.
- Trigger request with out-of-range slot index (debug/manual call).
- Verify `InventoryEventBus.inventory_request_rejected` is emitted with structured reason and slot index.

## Scenario D: Drag Move Request Path
- Drag one slot item onto another valid slot.
- Expect request path:
  - `InventoryUI -> InventoryEventBus.player_item_move_requested`
  - `InventoryGateway -> InventoryIntent.move_slot -> InventoryArbiter -> InventoryCommand.move_slot -> InventoryCommandExecutor`
  - `InventoryRuntime.try_merge_or_move`
- Verify item stacks/slot data update and no direct UI->Runtime move call exists.

## Scenario E: Drag Out Discard Request Path
- Drag one slot item outside inventory bounds.
- Expect request path:
  - `InventoryUI -> InventoryEventBus.player_item_discard_requested`
  - `InventoryGateway -> InventoryIntent.discard_slot -> InventoryArbiter -> InventoryCommand.discard_slot -> InventoryCommandExecutor`
  - `InventoryRuntime.discard_slot`
- Verify world drop event is emitted and no direct UI->Runtime discard call exists.

## Scenario F: Add Item Request Path
- Trigger item pickup or task reward item grant.
- Expect request path:
  - `StandardWorldItemPickupPort / LevelTaskManager -> InventoryGateway.request_add_item`
  - `InventoryIntent.add_item -> InventoryArbiter -> InventoryCommand.add_item -> InventoryCommandExecutor`
  - `InventoryRuntime.add_item`
- Verify return value carries `left_count` semantics and no non-debug direct writer bypasses gateway.
