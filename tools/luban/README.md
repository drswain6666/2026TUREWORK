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

- 下载并编译 Luban (`Luban.dll`)；构建完成后会删除上游包内的 `luban-v4.5.0/docs`（文档站资源，不参与导表），并在 `luban-v4.5.0` 根目录写入空文件 `.gdignore`，避免 Godot 把 Luban 树当作项目资源扫描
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
4. stats 收尾：同步 `resources/stats/**` 数值 `.tres`、校验 `LevelEntry_*` 字段完整性，并对账合并 JSON 与 `.tres` 的 `speed` / `max_health`（与 `gen_stats.bat` 一致）

若 **git 未识别到你刚改的 Excel**（未暂存、未跟踪等），请使用：`python tools/luban/run_all_export.py --force` 或环境变量 `LUBAN_FORCE_EXPORT=1`。

## Stats 数值 `.tres` 约定（防移速/生命等落回脚本默认）

- **不要**在 Godot 里手改 `resources/stats/characters`、`resources/stats/enemies` 下按 ID 命名的 `.tres` 里的 **`level_entries` 子资源结构**；调数优先改 Excel，或仅在 `.tres` 试数后走 **`Luban/.tres回写`** 写回主表再导表。
- **`LevelEntry_*` 字段列表唯一来源**：[`stats_level_entry_contract.py`](stats_level_entry_contract.py)。增删字段须先改该文件，再调整 `sync_stats_json_to_tres.py` 等逻辑；[`validate_stats_tres_level_entries.py`](validate_stats_tres_level_entries.py) 与对账脚本从该模块引用键列表。
- **本地/CI 校验脚本**：`validate_stats_tres_level_entries.py`（子资源必填行）、`validate_stats_tres_vs_merged_db.py`（与 `enemies_db.json` / `characters_db.json` 中按等级行比对 `speed`、`max_health`）。`gen_stats.bat` 与 `run_all_export.py` 收尾均会执行。
- **CI**：仓库 [`.github/workflows/stats-tres-validate.yml`](../../.github/workflows/stats-tres-validate.yml) 在 push/PR 上执行上述校验与 `validate_stats_tables.py`。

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
   stats 类须在同步后执行 [`validate_stats_tres_level_entries.py`](validate_stats_tres_level_entries.py) 与 [`validate_stats_tres_vs_merged_db.py`](validate_stats_tres_vs_merged_db.py)（与合并 JSON 对账 `speed`/`max_health`），保证每个 `LevelEntry_*` 子资源显式写出与 [`sync_stats_json_to_tres.py`](sync_stats_json_to_tres.py) 一致的字段；字段键列表以 [`stats_level_entry_contract.py`](stats_level_entry_contract.py) 为准，避免依赖 [`level_base_stats_entry.gd`](../../src/framework/stats/entity/level_base_stats_entry.gd) 默认值（如移速 300）。
2. **导表编排**：在 [`run_all_export.py`](run_all_export.py) 的 `SYSTEM_RULES` 增加一条：`excel_prefixes`（`tables/<新目录>/`）+ `command`（调用上述 bat）。
3. **回写编排**：在 [`run_all_tres_sync.py`](run_all_tres_sync.py) 的 `SYSTEM_RULES` 增加一条：`tres_prefixes`（`resources/stats/<新目录>/`）+ `script`（`sync_*_tres_to_excel.py`）。
4. **文档**：在 `tables/<新目录>/README.md` 与 `学习报告/系统指南/` 下补充流程说明；若扩展 `LevelEntry_*` 字段，须先更新 [`stats_level_entry_contract.py`](stats_level_entry_contract.py)，再改 `sync_stats_json_to_tres.py` 等。

## 系统流程文档

完整流程与表结构变更规范见：

- `学习报告/系统指南/Buff配置数据流程文档.md`
- `学习报告/系统指南/Skill配置数据流程文档.md`
- `学习报告/系统指南/Stats配置数据流程文档.md`
- `学习报告/系统指南/统一导表与回写说明.md`
