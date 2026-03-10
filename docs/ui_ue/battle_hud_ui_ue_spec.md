# BattleHUD UI/UE 规范（轻量运动）

## 范围与约束

- 当前版本锁定现有 `BottomMainHud` 尺寸，不再改动布局体量。
- 本规范仅约束视觉一致性、交互反馈节奏、组件状态与验收标准。
- 适用模块：技能按钮、属性面板、血能条、中心等级经验区、升级提示。

## 视觉规范

### 信息层级

- 一级信息：技能可释放状态（冷却、施放中、能量不足、可升级）。
- 二级信息：生命/能量当前值与变化反馈。
- 三级信息：属性值与辅助文本。

### 字体与可读性

- 主数值（冷却/关键读数）建议 `18-24`。
- 次级数值（属性/资源文本）建议 `13-18`。
- 所有文本必须有描边或足够对比，避免草地背景吞字。

### 配色分工

- 主背景：深蓝灰，降低视觉噪音。
- 交互高亮：浅金或亮青，仅用于可交互和可升级。
- 语义色：
  - 成功/可用：绿色
  - 资源：蓝色
  - 警告：黄色
  - 不可用：灰色

## 组件规范

## 1) SpellButton

- 必备状态：
  - `default`
  - `hover`
  - `pressed`
  - `cooldown`
  - `casting`
  - `upgrade`
  - `disabled`
- 状态优先级：
  - `disabled > casting > cooldown > upgrade > hover > default`
- 显示规则：
  - 冷却遮罩仅在冷却中显示。
  - 升级按钮仅在可升级且未满级显示。
  - 键位标签不随图标抖动。

## 2) PlayerVitalsPanel

- 血条与能量条必须分层明确，数值保持居中对齐。
- 低血量建议增加轻微警示（颜色偏暖但不过饱和）。
- 更新时使用平滑过渡，不做硬跳变。

## 3) PlayerStatsPanel

- 栅格对齐优先，字段名与值采用固定列宽感知。
- 同类数值格式统一（整数/百分比/保留位数）。

## UE 动效规范

### 时长节奏

- `fast`: 0.08s（hover、轻反馈）
- `normal`: 0.12s（常规回弹）
- `slow`: 0.18s（提示类强调）

### 交互反馈

- 悬停：`scale 1.00 -> 1.04`
- 按下：`scale 1.04 -> 0.97`
- 抬起：回弹到 `1.04`（仍悬停）或 `1.00`（移出）
- 可升级：按钮轻脉冲（颜色或透明度），不应遮挡技能图标主体

### 性能约束

- 动效必须由状态变化触发，不在每帧重复创建 tween。
- 冷却文本节流更新，避免每帧字符串重组。

## 交互一致性清单

- 鼠标与快捷键触发行为一致。
- 冷却中禁止释放；施放中显示反馈但不造成“黑掉”错觉。
- 能量不足需有清晰可辨反馈（颜色或文案）。

## 验收标准

- 视觉：不改变当前 HUD 体量前提下，层级清晰、可读性稳定。
- 交互：状态切换连贯，无闪烁、无跳帧感。
- 性能：战斗场景下 HUD 动效无明显卡顿。

## 对应实现文件

- `src/ui/battle_hud/battle_hud.tscn`
- `src/ui/battle_hud/components/spell_button/spell_button.tscn`
- `src/ui/battle_hud/components/spell_button/spell_button.gd`
- `src/ui/battle_hud/components/player_stats_panel/player_stats_panel.tscn`
- `src/ui/battle_hud/components/player_vitals_panel/player_vitals_panel.tscn`
