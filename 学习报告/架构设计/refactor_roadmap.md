# Refactor Roadmap

## Scope

This roadmap covers the architecture work requested in the current round.

- Item 1: reduce `Entity` responsibility
- Item 2: split `AbilityController`
- Item 3: split `PlayScene`
- Item 4: classify and reduce autoload coupling
- Item 5: design only, no implementation yet
- Item 6: deferred

## Current Status

- `Entity` has started moving progression and lifecycle logic into runtime helpers.
- `AbilityController` is still the largest orchestration hotspot.
- `PlayScene` still mixes scene bootstrapping, player session flow, and level session flow.
- Autoload usage is still convenient but too implicit for long-term maintenance.

## Target Boundaries

### Item 1: Entity

Target role for `Entity`:

- public API surface for gameplay systems
- component lookup and cache invalidation
- lifecycle orchestration only
- physics loop entrypoint only

Logic that should live outside `Entity`:

- progression initialization and exp leveling
- death and revive flow
- collision lifecycle helpers
- damage application helpers
- corpse cleanup helpers

Target files:

- `src/framework/entities/entity.gd`
- `src/framework/entities/entity_progression_runtime.gd`
- `src/framework/entities/entity_lifecycle_runtime.gd`
- existing helper scripts remain focused and reusable

Compatibility rule:

- keep `Entity.apply_damage`, `Entity.heal`, `Entity.die`, `Entity.revive`, `Entity.add_experience`, and skill-query methods stable

### Item 2: AbilityController

Target role for `AbilityController`:

- façade and public API for other systems
- wiring between loadout, progression, cast runtime, and range runtime

Planned helper modules:

- `ability_loadout_runtime.gd`
- `ability_progression_runtime.gd`
- `ability_cast_runtime.gd`
- `ability_range_runtime.gd`

Target ownership split:

- loadout: slot assignment, UI slot data, basic/passive/slot references
- progression: skill points, level state, unlock and upgrade decisions
- cast runtime: casting, interrupt, cooldown, sustained toggles, fail reasons
- range runtime: attack range cache, sensor sync, approach-cast range checks

Compatibility rule:

- keep `AbilityController` methods used by HUD, entity, and hero scripts stable during the split

### Item 3: PlayScene

Target role for `PlayScene`:

- scene composition root
- node lookup and coordinator wiring

Planned coordinators:

- `play_scene_bootstrap.gd`
- `player_session_coordinator.gd`
- `level_session_coordinator.gd`

Ownership split:

- bootstrap: resolve nodes and initialize scene services
- player session: hero select, spawn, death, revive, camera follow
- level session: wave flow, win/fail, next-wave confirm, result notification

Compatibility rule:

- do not rename scene tree nodes in the first pass

### Item 4: Autoload Cleanup

Classification rule:

- event buses: allowed as autoload
- read-only repositories: allowed with tighter access discipline
- flow and scene services: should be accessed mainly by scene/coordinator layer

Expected outcome:

- gameplay framework stops depending directly on flow/navigation singletons
- fewer hidden cross-layer calls
- scene transition authority becomes explicit

## Execution Order

1. Finish `Entity` cleanup and make helper split explicit.
2. Split `AbilityController` without changing external callers first.
3. Split `PlayScene` into coordinators.
4. Reduce autoload coupling after the new scene/controller boundaries exist.

## Item 5 Proposal

Item 5 should stay design-only for now.

### Problem

Too many runtime rules are currently inferred from controller branches instead of explicit data.

Examples:

- skill unlock behavior
- sustained skill handling
- approach-cast behavior
- cooldown policy
- passive registration rules
- attack-range behavior

### Proposed Direction

Introduce a dedicated behavior-definition resource layer instead of pushing more responsibility into `AbilityStats`.

Suggested resource:

- `AbilityBehaviorProfile`

Suggested fields:

- `skill_type`
- `unlock_policy`
- `upgrade_policy`
- `cast_policy`
- `cooldown_policy`
- `energy_policy`
- `range_policy`
- `sustained_policy`
- `approach_cast_policy`

Relationship model:

- `AbilityStats` keeps numbers
- `AbilityBehaviorProfile` keeps runtime rules
- `AbilityController` reads both through small runtime helpers

### Why This Direction

- separates numeric tuning from runtime behavior
- reduces controller branching over time
- makes hero ability authoring more predictable
- supports future editor tooling and validation

### Not In This Round

- no resource migration yet
- no table/schema rewrite yet
- no gameplay behavior change yet

## Manual Regression Checklist

Use this after each phase:

- enter play scene
- hero select and direct-start path
- basic attack
- active skill cast on each slot
- sustained skill toggle and drain
- enemy death reward
- player death and revive
- next-wave confirm flow
- win and fail result flow
