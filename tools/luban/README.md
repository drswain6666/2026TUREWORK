# Buff Luban 工具链

该目录提供 Buff 配置的本地导表工具链，规则如下：

- Excel 是权威数据源（最终以 Excel 导出结果写入 `resources/config/buff_db.json`）。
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

## 日常导表

双击：

`tools/luban/gen.bat`

流程：

1. 预检 Excel 规则（ID 唯一、必填项、参数格式等）
2. Luban 校验并导出两张中间 JSON 到 `tools/luban/generated`
3. 检查 Excel 与 `.tres` 差异（仅警告）
4. 以 Excel 为准合并生成 `resources/config/buff_db.json`
5. 自动将基础字段回写到 `resources/buffs/**/*.tres`

## 编辑器内调用

在 Godot 顶部菜单可直接点击：

- `Luban/导表生成buff_db`
- `Luban/.tres回写Excel`
- `Luban/预检Excel配置`

## 回写调试数据（可选）

当你在 `.tres` 里调完数值，想回写 Excel 主表时，双击：

`tools/luban/从tres回写Excel.bat`

该脚本会按 `buff_id` 覆盖 `buff_base.xlsx` 的：

- `buff_name`
- `description`
- `buff_type`
- `duration`

## 系统流程文档

完整流程与表结构变更规范见：

- `学习报告/系统指南/Buff配置数据流程文档.md`
