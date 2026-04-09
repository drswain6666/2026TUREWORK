# Progression Chain Gate Checklist

## Scenario A: Spell Upgrade Request Path
- Enter battle scene with a controllable hero.
- Ensure skill points are available (level up or debug grant).
- Click `+` on a skill slot in spell bar.
- Expect request path: `SpellBar -> ProgressionEventBus.request_upgrade_skill -> Hero.try_upgrade_skill`.
- Verify skill level increases and skill points decrease.

## Scenario B: Attribute Select Request Path
- Ensure at least one skill point is available.
- Click attribute upgrade entry button.
- Expect request path: `AttributeUpgradeButton -> ProgressionEventBus.request_attribute_select -> AttributeProgressionRuntime.try_open_attribute_select`.
- Verify attribute selection UI opens and 3 options are shown.

## Scenario C: Invalid Request Is Rejected Safely
- Trigger upgrade request with empty skill id (debug/manual call).
- Trigger attribute request with null entity (debug/manual call).
- Verify warnings are logged by `ProgressionEventBus`.
- Verify no runtime crash and no state corruption.

## Scenario D: No Combat Bus Bypass
- Static grep check in CI/local gate:
  - `CombatEventBus.emit_request_upgrade_skill` must not exist.
  - `CombatEventBus.emit_request_attribute_select` must not exist.
  - `CombatEventBus.request_upgrade_skill` signal must not exist.
  - `CombatEventBus.request_attribute_select` signal must not exist.

## Scenario E: Structured Reject Observability
- Trigger skill upgrade when no skill points are available.
- Trigger attribute open when level is below unlock or points are 0.
- Verify `ProgressionEventBus.progression_request_rejected` is emitted with structured `reason` and `request_kind`.
- Verify BattleHUD receives this signal and shows readable failure float text.
