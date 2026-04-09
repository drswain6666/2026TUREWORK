# Combat Main Chain Regression Checklist

Scope: combat intent -> arbiter -> state machine -> character state scripts.

## Always-run gates

Run:

```powershell
powershell -ExecutionPolicy Bypass -File tools/verify_combat_main_chain.ps1
```

Must pass:

- Headless editor boot
- Headless runtime boot
- STOP/CLEAR_TARGET normalization invariant
- Idle auto-attack trigger invariant
- Compatibility reader mapping invariant

## Manual combat scenarios (A/B/C/D)

1. Scenario A: Hero idle, monster enters basic attack range.
Expected: hero auto transitions to `chase/attack` and starts basic attack without player input.

2. Scenario B: Hero move then stop, monster enters range.
Expected: hero can auto attack after stop; no permanent idle block.

3. Scenario C: Monster enters while basic attack cooldown is active.
Expected: hero tracks/chases until cooldown ready, then attacks.

4. Scenario D: Current target dies/invalidates, new target enters range.
Expected: auto attack flow recovers and continues on valid target.

## Review trigger rule

If any change touches one of the following, rerun full gate + A/B/C/D:

- `src/core/combat/combat_actor_state_machine.gd`
- `src/content/entities/character/states/character_idle.gd`
- `src/content/entities/character/states/character_chase.gd`
- `src/content/entities/character/states/character_move.gd`
