# Luban 统一工具链

该目录提供多系统统一导表工具链，规则如下：

- **路径术语**：仓库根 `tables/` 为 **Excel 表源**（人工编辑）；`resources/luban_json/` 为 **Luban 合并 JSON**（`*_db.json`，勿手改，改表后重新导表）。勿与 `resources/audio/configs/`（`AudioConfig` 资源）混淆。
- **Buff 运行时**：`BuffRepository`（Autoload）索引的是导表同步后的 **`resources/stats/buffs/*.tres`**，不是直接读 `buff_db.json`；合并 JSON 用于链路产物与工具，详见 `学习报告/系统指南/Buff配置数据流程文档.md`。
- **图标路径**：技能 `skill_base` 的 `icon_path` 必填；Buff `buff_base` 的 `icon_path` 可空。二者非空时须 `res://` 开头，且禁止已废弃的 Raven 路径 `.../textures/icon/Free - Raven Fantasy Icons/...`（规则集中在 `tools/luban/luban_asset_paths.py`，由预检脚本引用）。
- Excel 是权威数据源（最终以 Excel 导出结果写入各系统 `*_db.json`）。
- `.tres` 仅用于快速调试；若与 Excel 冲突，只提示，不覆盖 Excel。
- 需要把 `.tres` 的临时调试值回写到 Excel 时，手动执行回写脚本。
- **物品表中文表头行**：`bootstrap_item_tables.py` 不写入第 4 行 `##comment`；生成或覆盖后执行  
  `tools/python/py312/python.exe tools/luban/ensure_item_tables_comment_row.py`  
  为 `tables/items/*.xlsx` 插入中文备注行（其它 `tables/` 下 xlsx 一般已自带该行）。

## 一次性安装 / 修复

**正常情况下**：仓库已包含 `tools/luban/.dotnet` 与 `tools/python/py312`，clone 后可直接跑日常导表，无需再装。若本地缺少 `tools/luban/.dotnet`，`gen_*.bat` 会尝试使用已在 **PATH** 中的 `dotnet`（需能运行 .NET 8 下的 `Luban.dll`）。

若上述目录缺失、损坏或需重装 / 升级 Luban 与依赖时，在仓库根目录执行：

`tools/luban/download_and_build_luban.bat`

它会自动：

- 下载并编译 Luban (`Luban.dll`)
- 安装本地 .NET SDK（放在 `tools/luban/.dotnet`）
- 安装本地 Python（放在 `tools/python/py312`）
- 安装 `openpyxl`

## 日常导表（统一入口）

双击：

`tools/luban/run_all_export.bat`

流程：

1. 读取 `git status`，自动识别变更的 Excel 所属系统（buff/skill/stats）
2. 按识别结果自动执行对应系统导表脚本（支持一次执行多个系统）
3. 每个系统内部仍执行预检、Luban 导出、合并 JSON、Excel->`.tres` 同步

## 编辑器内调用

在 Godot 顶部菜单可直接点击（与 `addons/excel_update` 插件注册项一致；与根目录 `run_all_export.bat` / `run_all_tres_sync.bat` 等价）：

- `Luban/导表生成`
- `Luban/.tres回写`

## 回写调试数据（统一入口）

当你在 `.tres` 里调完数值，想回写 Excel 主表时，双击：

`tools/luban/run_all_tres_sync.bat`

流程：
- 读取 `git status` 自动识别变更 `.tres` 所属系统
- buff 系统：回写 `tables/buffs/buff_base.xlsx`
- skill 系统：回写 `tables/abilities/skill_base.xlsx`
- stats 系统：回写 `tables/characters/characters_base.xlsx`、`tables/enemies/monster_base.xlsx`

## 新增配置系统（接入模板）

保持编辑器内仍只有 **`Luban/导表生成`** 与 **`Luban/.tres回写`** 两个入口；新系统通过编排规则接入，避免漏步骤导致 `.tres` 与表脱节。

1. **新建 `tools/luban/gen_<系统>.bat`**（可参考 [`gen_stats.bat`](gen_stats.bat)）：建议固定顺序为  
   **Excel 预检（validate_*.py）→ Luban 导出 → merge 合并 JSON → `sync_*_json_to_tres.py` → `.tres` 后检（若有）**。  
   stats 类须在同步后执行 [`validate_stats_tres_level_entries.py`](validate_stats_tres_level_entries.py)，保证每个 `LevelEntry_*` 子资源显式写出与 [`sync_stats_json_to_tres.py`](sync_stats_json_to_tres.py) 一致的字段，避免依赖 [`level_base_stats_entry.gd`](../../src/framework/stats/entity/level_base_stats_entry.gd) 默认值（如移速 300，便于与表数据对比发现漏写）。
2. **导表编排**：在 [`run_all_export.py`](run_all_export.py) 的 `SYSTEM_RULES` 增加一条：`excel_prefixes`（`tables/<新目录>/`）+ `command`（调用上述 bat）。
3. **回写编排**：在 [`run_all_tres_sync.py`](run_all_tres_sync.py) 的 `SYSTEM_RULES` 增加一条：`tres_prefixes`（`resources/stats/<新目录>/`）+ `script`（`sync_*_tres_to_excel.py`）。
4. **文档**：在 `tables/<新目录>/README.md` 与 `学习报告/系统指南/` 下补充流程说明；若扩展 `LevelEntry_*` 字段，须同步修改 `sync_stats_json_to_tres.py` 与 `validate_stats_tres_level_entries.py` 中的字段列表。

## 系统流程文档

完整流程与表结构变更规范见：

- `学习报告/系统指南/Buff配置数据流程文档.md`
- `学习报告/系统指南/Skill配置数据流程文档.md`
- `学习报告/系统指南/Stats配置数据流程文档.md`
- `学习报告/系统指南/统一导表与回写说明.md`
