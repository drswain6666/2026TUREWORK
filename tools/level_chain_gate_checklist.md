# Level Chain Behavior Checklist

## Scenario A: Start Level Session
- Start a PlayScene level.
- Verify `LevelGateway` creates session progression runtime.
- Verify `EnemyLevelManager` receives runtime and can spawn by wave.

## Scenario B: Task Progress Write Path
- Trigger task progress delta in `LevelTaskManager`.
- Verify path is `LevelTaskManager -> LevelEventBus -> LevelGateway -> LevelRuntimeState`.
- Verify `ProgressionEventBus.level_progress_changed` still updates HUD label.

## Scenario C: Seed Progress for Level 50001
- Enter level config `50001.tres`.
- Verify seed progress uses `LevelGateway.request_set_level_progress(1.0)`.
- Verify progress-dependent wave selection remains consistent.

## Scenario D: Level Facts Event Bus
- Verify map corruption updates are emitted through `LevelEventBus.map_corruption_changed`.
- Verify task hint, guide markers, and reach zone visuals are emitted through `LevelEventBus`.
- Verify `PlaySceneBootstrap` and HUD consume task/corruption facts from `LevelEventBus`.

## Scenario E: Task/Chest Runtime Routing
- Verify level start routes task runtime startup through `LevelGateway.request_start_task_runtime(...)`.
- Verify level start routes chest runtime startup through `LevelGateway.request_start_chest_runtime(...)`.
- Verify level win/fail routes task/chest runtime stop through `LevelGateway` stop requests.

## Scenario F: Enemy Runtime Routing
- Verify level start routes enemy runtime startup through `LevelGateway.request_start_level_enemy_runtime(...)`.
- Verify enemy timer tick routes through `LevelGateway.request_tick_level_enemy_runtime(...)`.
- Verify enemy death report routes through `LevelGateway.report_level_enemy_died(...)`.
- Verify task scripted spawn/despawn routes through `LevelGateway` scripted enemy requests.
- Verify level win/fail routes enemy runtime stop through `LevelGateway.request_stop_level_enemy_runtime(...)`.

## Scenario G: Enemy Decision Ownership
- Verify `EnemyLevelManager` does not perform `select_matching_wave(...)`.
- Verify wave matching and spawn-queue planning happen in `LevelArbiter`.
- Verify `EnemyLevelManager` only executes spawn plans and node lifecycle callbacks.

## Scenario H: Enemy Repository Ownership
- Verify enemy scene lookup resolves from `EnemyRepository`.
- Verify `EnemyLevelManager` no longer scans `res://resources/stats/enemies` via `DirAccess`.
