# Buff Chain Gate Checklist

## Scenario A: Apply Buff
- Trigger a skill/component that applies a buff.
- Expect: request goes through `BuffRuntimeGateway.try_apply`.

## Scenario B: Remove Buff
- Trigger toggled buff off or explicit remove path.
- Expect: request goes through `BuffRuntimeGateway.try_remove`.

## Scenario C: Remove By Source
- Re-sync equipment or clear source-bound buffs.
- Expect: request goes through `BuffRuntimeGateway.remove_by_source`.

## Scenario D: Passive/Hit Routing
- Projectile hit buff and on-hit buff both apply correctly.
- Expect: no direct `get_component(BuffComponent)` calls in routed files.
