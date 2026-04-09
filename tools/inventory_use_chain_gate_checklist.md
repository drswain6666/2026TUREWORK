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
