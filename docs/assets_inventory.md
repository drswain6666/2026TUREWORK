# `assets/` 盘点快照

> 说明：原「迁移前基线」已随 `assets/textures/` 拆除而过时；以下为 **2026-03 重组后** 的目录要点。

## 重组结果（摘要）

| 路径 | 用途 |
|------|------|
| `assets/game/` | **自有**素材占位（当前含 `player/`、`weapons/` 子目录与 `.gitkeep`） |
| `assets/third_party/` | **第三方**占位目录（空，待按需归档） |
| `assets/icon/` | 原 Raven 图标包（由 `textures/Free - Raven Fantasy Icons` 迁入） |
| `assets/map/Cute_Fantasy_Free/` | 地图用 Cute Fantasy 素材（由 `textures/Cute_Fantasy_Free` 迁入） |
| `assets/enemies/demon/`、`skeleton/`、`chest/` | 与实体目录名一致的敌人贴图（`chest` 含原 `map/Chest_*.png`） |

已删除仓库中的 **`assets/textures/`**（含未引用的 `textures/effect/` 与多余敌人变体；若仍需其中文件，需从备份或原版资源包恢复）。

## 表数据与 Luban

- `resources/luban_json/buff_db.json`、`skill_db.json` 内图标路径已批量改为 `res://assets/icon/...`。**若 Excel 表源仍写旧路径，下次导表会覆盖 JSON**，请同步改表。
- 预检常量：`tools/luban/luban_asset_paths.py` 中 `RAVEN_ICON_PREFIX` 已为 `res://assets/icon/Separated Files/64x64/`。

## 待补齐资源（工程引用存在、文件缺失）

- `res://assets/game/player/AnimationSheet_Character.png`
- `res://assets/game/weapons/lightsaber_blue.png`
- `res://assets/game/weapons/dagger.png`

将对应 PNG 放入上述路径即可恢复 `character.tscn` 与投掷物表现。

## 相关规范

见 [assets_conventions.md](./assets_conventions.md)。
