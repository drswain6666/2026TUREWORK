# Item Pickup Chain Gate Checklist

## Scenario A: Right-Click Pickup Request
- Right click a dropped item.
- Expect: input emits `player_item_pickup_requested` event.

## Scenario B: Walk-To-Pickup
- Trigger pickup while out of range.
- Expect: world item runtime submits move intent, then completes pickup on range enter.

## Scenario C: Pickup Port Boundary
- Ensure world item runtime writes inventory through pickup port only.
- Expect: inventory write path is `_pickup_port.try_add_item`.

## Scenario D: Drop Event Path
- Drop an item from inventory.
- Expect: inventory runtime emits drop event; world item runtime handles spawn.
