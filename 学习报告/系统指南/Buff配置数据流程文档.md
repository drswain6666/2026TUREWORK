# Buff 配置数据流程文档

本文档说明当前项目中 **Excel -> JSON -> `.tres` -> 运行时** 的标准流程，以及新增/删除/修改数据和新增/删除表的操作规范。

## 1. 当前数据架构

- 权威数据源：`tables/buffs/buff_base.xlsx`、`tables/buffs/buff_effects.xlsx`
- 导表产物：
  - 中间数据：`tools/luban/generated/tb_buff_base.json`、`tools/luban/generated/tb_buff_effects.json`
  - 运行时总表：`resources/luban_json/buff_db.json`
- 调试资源：`resources/stats/buffs/*.tres`（用于可视化调试，非权威）
- **运行时读取（权威）**：`src/core/autoload/buff_repository.gd` 递归扫描 `resources/stats/buffs/**/*.tres` 构建 `buff_id -> BuffData` 索引；**游戏内逻辑请以该索引为准**。
- **`buff_db.json` 角色**：Luban 合并总表，用于导表链路、 diff、工具脚本与文档对照；**不要**在运行时把它当作唯一数据源（除非未来改为 JSON 直读并删除 `.tres` 索引路径）。

## 2. 一次导表完整链路

使用方式（二选一）：
- 双击：`tools/luban/run_all_export.bat`（统一入口，自动识别 buff/skill 等系统）
- Godot 菜单：`Luban/导表生成`

执行步骤：
1. 预检 Excel（字段必填、ID 唯一、参数格式、引用关系）。
2. Luban 读取 Excel 和 `tools/luban/schema/buff_schema.xml`，导出中间 JSON。
3. 执行 Excel 与 `.tres` 冲突检查（仅检查并提示）。
4. 合并中间 JSON，生成 `resources/luban_json/buff_db.json`。
5. 把基础字段从 `buff_db.json` 回写到 `resources/stats/buffs/*.tres`。

预检入口：
- 双击 `tools/luban/预检Excel配置.bat`
- 或 Godot 菜单 `Luban/预检Excel配置`

## 3. 配置数据操作流程

### 3.1 新增 Buff（新增一条数据）

1. 在 `buff_base.xlsx` 新增一行，填写唯一 `buff_id`。
2. 在 `buff_effects.xlsx` 新增该 `buff_id` 对应效果行：
   - 至少填 `buff_id/effect_order/effect_type/enabled`
   - 有参数时填写 `param_key/param_type/param_value`
3. 先运行预检（建议养成固定习惯）。
4. 运行 `tools/luban/gen.bat`。
5. 进游戏验证效果；如需调试 `.tres`，检查 `resources/stats/buffs/<buff_id>.tres`。

### 3.2 修改 Buff（修改已有数据）

1. 改 Excel（优先改 `buff_base.xlsx`，效果改 `buff_effects.xlsx`）。
2. 先运行预检。
3. 运行 `tools/luban/gen.bat`。
4. 验证：
   - `resources/luban_json/buff_db.json` 对应字段已更新
   - 游戏内效果正确

### 3.3 删除 Buff（删除一条数据）

1. 从 `buff_base.xlsx` 删除该 `buff_id` 行。
2. 从 `buff_effects.xlsx` 删除该 `buff_id` 全部效果行。
3. 搜索并清理场景/技能对该 `buff_id` 的引用（如 `buff_id = &"xxxx"`）。
4. 先运行预检，确认无残留引用/格式错误。
5. 运行 `tools/luban/gen.bat` 并验证无缺失资源错误。

### 3.4 `.tres` 调试回写 Excel（可选）

使用方式：
- 双击 `tools/luban/run_all_tres_sync.bat`（统一入口，自动识别变更系统）
- 或 Godot 菜单 `Luban/.tres回写`

说明：
- 仅回写 `buff_base.xlsx` 的基础字段。
- 如果 Excel 文件被占用（Excel/WPS 打开中），脚本会提示先关闭文件再重试。

## 4. 表结构变更流程（新增表 / 删除表）

### 4.1 新增表

假设新增 `buff_xxx.xlsx`：

1. 新建 Excel 并按 Luban 头格式填写：`##var`、`##type`、`##group`、`##comment`。
2. 在 `tools/luban/schema/buff_schema.xml`：
   - 新增 bean 定义
   - 新增 table 定义（input/output/mode/index）
3. 运行 `tools/luban/gen.bat`，确认生成新 `tb_*.json`。
4. 如果要进入运行时：
   - 更新 `tools/luban/merge_luban_json_to_buff_db.py`
   - 更新 `src/core/autoload/buff_repository.gd` 的解析与映射逻辑
5. 补充文档与示例数据，完成回归测试。

### 4.2 删除表

1. 先确认该表数据不再被 `merge_luban_json_to_buff_db.py` 和 `BuffRepository` 使用。
2. 从 `buff_schema.xml` 移除对应 table/bean。
3. 删除 Excel 文件（如不再需要）。
4. 清理相关脚本中的读取逻辑和文档说明。
5. 运行 `tools/luban/gen.bat`，验证链路无报错。

## 5. 关键约束与风险防护

- `buff_id` 必须唯一，推荐数字字符串（如 `1001`）。
- `buff_effects.xlsx` 中同一效果（同 `buff_id + effect_order + effect_type`）下：
  - `param_key` 不允许重复（已加校验，重复会失败并报错）。
- Excel 才是权威来源，`.tres` 仅调试用途。
- `icon_path`：可空；非空时须以 `res://` 开头，且**禁止**已废弃的 Raven 路径段（`.../textures/icon/Free - Raven Fantasy Icons/...` 或 `.../textures/Free - Raven Fantasy Icons/...`），应改为 `res://assets/icon/Separated Files/64x64/...`（与技能表共用规则，实现见 `tools/luban/luban_asset_paths.py`）。
- 删除 Buff 前必须先清理场景引用，否则进游戏会报资源/节点错误。

## 6. 提交前检查清单

1. 运行 `tools/luban/gen.bat` 成功。
2. 打开 `resources/luban_json/buff_db.json`，确认关键 Buff 字段正确。
3. 进游戏验证至少一个新增/修改 Buff 场景。
4. 若改了表结构，同步检查：
   - `buff_schema.xml`
   - `merge_luban_json_to_buff_db.py`
   - `buff_repository.gd`
   - 本文档与 `tools/luban/README.md`
