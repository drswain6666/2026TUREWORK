# Runtime Boundaries

This folder is the first-stop boundary for runtime callers outside repository internals.

- `GameFlow` owns manifest loading and scene-level flow transitions.
- `GameData` is the read boundary for character, item, skill, buff, and gameplay-feel data.
- `InventoryRuntime` is the runtime access boundary for `PlayerInventory`.

Callers in `src/content/` and `src/ui/` should depend on these boundaries instead of adding new thin facades in `src/core/`.
