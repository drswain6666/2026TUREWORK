# Luban 统一工具链

该目录提供多系统统一导表工具链，规则如下：

- **路径术语**：仓库根 `tables/` 为 **Excel 表源**（人工编辑）；`resources/luban_json/` 为 **Luban 合并 JSON**（`*_db.json`，勿手改，改表后重新导表）。勿与 `resources/audio/configs/`（`AudioConfig` 资源）混淆。
- **Buff 运行时**：`BuffRepository`（Autoload）索引的是导表同步后的 **`resources/stats/buffs/*.tres`**，不是直接读 `buff_db.json`；合并 JSON 用于链路产物与工具，详见 `学习报告/系统指南/Buff配置数据流程文档.md`。
- **图标路径**：技能 `skill_base` 的 `icon_path` 必填；Buff `buff_base` 的 `icon_path` 可空。二者非空时须 `res://` 开头，且禁止已废弃的 Raven 路径 `.../textures/icon/Free - Raven Fantasy Icons/...`（规则集中在 `tools/luban/luban_asset_paths.py`，由预检脚本引用）。
- Excel 是权威数据源（最终以 Excel 导出结果写入各系统 `*_db.json`）。
- `.tres` 仅用于快速调试；若与 Excel 冲突，只提示，不覆盖 Excel。
- 需要把 `.tres` 的临时调试值回写到 Excel 时，手动执行回写脚本。

## 一次性安装

在仓库根目录执行：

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

## 系统流程文档

完整流程与表结构变更规范见：

- `学习报告/系统指南/Buff配置数据流程文档.md`
- `学习报告/系统指南/Skill配置数据流程文档.md`
- `学习报告/系统指南/Stats配置数据流程文档.md`
- `学习报告/系统指南/统一导表与回写说明.md`
