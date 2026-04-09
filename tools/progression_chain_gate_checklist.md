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

## Scenario B2: Attribute Apply Request Path
- In attribute selection UI, click one option card.
- Expect request path: `AttributeSelectUI -> ProgressionEventBus.request_attribute_apply -> ProgressionGateway -> ProgressionIntent -> ProgressionArbiter -> ProgressionCommandExecutor -> AttributeProgressionRuntime.apply_attribute_option`.
- Verify UI only closes after `ProgressionEventBus.attribute_selected` is emitted.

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

## Scenario F: Behavior Regression Triad
- Case 1: `SKILL_POINTS_NOT_ENOUGH`
  - Ensure skill points are 0.
  - Click skill upgrade button.
  - Expect reject reason `SKILL_POINTS_NOT_ENOUGH`.
- Case 2: `SKILL_MAX_LEVEL`
  - Bring one skill to max level.
  - Click its upgrade button again.
  - Expect reject reason `SKILL_MAX_LEVEL`.
- Case 3: `ATTRIBUTE_NOT_UNLOCKED`
  - Keep character level below attribute unlock threshold.
  - Click attribute entry button.
  - Expect reject reason `ATTRIBUTE_NOT_UNLOCKED`.
