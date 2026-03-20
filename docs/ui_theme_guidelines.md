# UI Theme 规范（Pixel UI）

本文档用于约束后续 UI 实现，目标是：**视觉统一、低重复、可维护**。

## 1. 总原则

- 全局 UI 默认挂载 `res://src/ui/theme/pixel_ui_theme.tres`。
- 优先使用 `theme_type_variation`，避免在场景里散落 `theme_override_*`。
- Theme 做不到的视觉（例如 Button 文本阴影）才使用组件化方案。
- 同一语义样式必须复用同一个 Variation 名称，禁止同义多命名。

## 2. 命名约定

- Variation 使用语义命名，禁止按页面命名样式细节：
  - `PrimaryButton`
  - `HeroSelectButton`
  - `HeroSelectCard`
  - `HeroSelectTitle`
  - `TitleLabel`
- 组件节点使用 `unique_name_in_owner = true`，脚本通过 `%NodeName` 获取。

## 3. Theme 分层约束

- `Button` / `Label`：作为全局默认基线。
- `*Button` Variation：只定义按钮语义差异（色、字号、边框）。
- `*Card` Variation：只定义面板容器视觉（panel style）。
- 复杂布局（装饰、多层文本、特效）放在组件场景，不塞入 Theme。

## 4. 场景实现约束

- 禁止在按钮节点重复声明：
  - `theme_override_styles/normal/hover/pressed/focus`
  - `theme_override_font_sizes/font_size`
  - `theme_override_colors/font_color`
  除非是临时调试，并在合并前回收至 Theme。
- 文案应保持单一数据源，避免多节点重复硬编码同一文本。

## 5. 动效与可读性

- 背景动效默认低强度，不影响主交互可读性。
- 动效参数按场景材质配置，不在多个脚本里分散硬编码。
- 主交互区（按钮、标题）对比度优先于装饰效果。

## 6. 变更流程（建议）

1. 先在 `pixel_ui_theme.tres` 调整 Variation。
2. 再在场景节点切换 `theme_type_variation`。
3. 最后只保留必要的局部 override（通常 < 3 处）。
4. 提交前检查是否存在可回收的 `theme_override_*`。
