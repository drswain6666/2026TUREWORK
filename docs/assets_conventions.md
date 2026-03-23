# `assets/` 目录与命名规范

## 定位

- **`res://assets/`**：原始美术与音频素材根目录（贴图序列、WAV、第三方包内文件等）。
- **`res://resources/`**：引擎资源与数据模具（`.tres`、Theme、Luban 合并 JSON 等），可引用 `res://assets/`，**不把整棵素材树迁入 `resources/`**。

与架构总览见根目录 `.cursorrules`「目录结构」；可玩内容场景与脚本仍以 `src/content/` 约定为准（参见 `学习报告/架构设计/内容资产目录约定.md`）。

## 自有与第三方

- **`assets/game/`**：项目**自有**贴图/序列等（按子目录分类，如 `game/player/`、`game/weapons/`）。
- **`assets/third_party/`**：可选的第三方归档入口；字体类第三方仍推荐 `assets/fonts/third_party/<vendor>/`。

## 命名规则

1. **目录与文件名**：优先 **小写 ASCII + 下划线**（`snake_case`），**避免空格**；第三方整包解压后应重命名顶层文件夹再入库。
2. **保留扩展名与 Godot 约定**：`.png`、`.wav`、`.otf` 等保持小写；`.import` 由引擎维护，移动资源后应确认 `source_file` 与磁盘路径一致。
3. **新建资源**：新增目录须符合上述规则。

## 当前约定路径（与代码对齐）

| 区域 | 路径 |
|------|------|
| 技能/Buff 等 UI 图标（Raven 包） | `res://assets/icon/Separated Files/64x64/` 等 |
| 地图 Cute Fantasy | `res://assets/map/Cute_Fantasy_Free/...` |
| 敌人贴图 | `res://assets/enemies/<demon|skeleton|chest>/...`（与 `src/content/entities/enemies/<id>/` 的 id 一致） |
| 英雄精灵 | 仍多为 `res://assets/character/<hero_id>/...` |

**注意**：仓库中**不再有**统一的 `assets/textures/` 根；旧文档若提到该路径，以本文件为准。

## 与 Luban / 表数据

- 图标等 `res://` 路径若出现在 **`resources/luban_json/`**，应以 **Excel 表源** 为真，改表后重新导表。
- Python 预检见 [`tools/luban/luban_asset_paths.py`](../tools/luban/luban_asset_paths.py)（`RAVEN_ICON_PREFIX`、废弃路径段校验）。

## 迁移单批检查清单

1. 使用 `git mv` 或 Godot 文件系统移动，保留 `.import` 与 `uid`。
2. 全局替换旧 `res://assets/...` 字符串（`.gd`、`.tscn`、`.tres`、`project.godot`、`.import`）。
3. 若有表字段：改表 → 导表。
4. 打开关键场景与主菜单，确认无丢失引用。

## 盘点数据

见 [assets_inventory.md](./assets_inventory.md)。
