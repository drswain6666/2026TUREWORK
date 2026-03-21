# UI Theme 规范（Pixel UI）

**文档导航**：仓库文档索引见 [docs/README.md](./README.md) 与 [学习报告/README.md](../学习报告/README.md)。

本文档用于约束后续 UI 实现，目标是：**视觉统一、低重复、可维护**。

## 1. 总原则

- 全局 UI 默认挂载 `res://src/ui/theme/pixel_ui_theme.tres`。
- **项目级兜底**：`project.godot` → `[gui] theme/custom` 已指向同一份 `pixel_ui_theme.tres`，未在节点上显式挂 Theme 的 `Control` 仍会继承该主题（减少遗漏；子场景仍建议根节点显式引用，便于单独编辑预览）。
- **可复用 UI 子场景（`PackedScene`）**：根节点须 **直接引用** 同一份 `pixel_ui_theme.tres`（勿复制资源），以便单独打开子场景时 `theme_type_variation` 仍能解析；与父场景重复引用同一 `.tres` 在运行时无害。战斗 HUD 相关组件、标题条、`ShadowTextButton`、头顶血条等均已按此处理。
- 优先使用 `theme_type_variation`，避免在场景里散落 `theme_override_*`。
- Theme 做不到的视觉（例如 Button 文本阴影）才使用组件化方案。
- 同一语义样式必须复用同一个 Variation 名称，禁止同义多命名。

## 2. 命名约定

- 当前默认优先复用 `Button` / `Label` 基线样式；没有明确复用价值时，不新增 Variation。
- **`Label` 字号变体（屏幕 HUD / 菜单）**：统一使用 **`Label_<字号>`**（下划线 + 数字），与 `font_size` 一致，例如 `Label_12`、`Label_36`；禁止再用 `LabelLarge` 等语义档名。
- **飘字用 `Label` 变体**：使用语义名 **`FloatText*`**（如 `FloatTextDamage`），与 `src/framework/vfx/float_text/` 场景对应；**不**使用 `Label_<字号>` 档名（飘字多为 `Node2D` 子树，与 HUD 字号档分工不同）。
- **其它控件变体**（`Button*`、`Panel*` 等）：使用**语义命名**，禁止按页面命名样式细节（示例：`PrimaryButton`、`DangerButton`）。
- 组件节点使用 `unique_name_in_owner = true`，脚本通过 `%NodeName` 获取。

## 3. Theme 分层约束

- `Button` / `Label`：作为全局默认基线；**`Label` 与 `Button` 共用同一套像素字体与默认字号**（均在 `pixel_ui_theme.tres` 中维护），描边/阴影仅在 Theme 内调整。
- **字体键要两边都写**：Godot 的 `Theme` 按控件类型存项，`Button/fonts/font` 与 `Label/fonts/font` **不会互相继承**；只配 `Label` 不会让 `Button` 自动用同一字体。规范做法是在 `pixel_ui_theme.tres` 里对 **`Button` 与 `Label` 都显式设置** `fonts/font`、`font_sizes/font_size`，并约定为**同一套基线**；以后改全局字体/默认字号时，**同一轮修改里同步改两处**（若按钮与正文必须不同，再用 `theme_type_variation` 分支，而不是在场景里散落 override）。
- `*Button` Variation：只定义按钮语义差异（色、字号、边框）。
- `*Card` / `Panel*` Variation：只定义面板容器视觉（`styles/panel`）。**统一使用 `StyleBoxTexture`（Kenney 九宫格贴图）**，与主按钮、主菜单卡片的像素框风格一致；**不要用 `StyleBoxFlat` 做正式 UI 面板/按钮底**（调试临时除外）。场景里只设 `theme_type_variation`，勿再挂 `theme_override_styles/panel`。
- **变体收敛优先**：新 UI 先复用现有通用变体，只有“视觉语义明显不同”才允许新增。
- **Label 字号档位**：基线 `Label` 为 **32**；业务字号从主题已登记的 **`Label_12` / `Label_16` / `Label_20` / `Label_28` / `Label_36`** 中选择（名称即像素字号）。`Label_12` 额外覆盖 `outline_size = 1` 以利小字可读。
- 复杂布局（装饰、多层文本、特效）放在组件场景，不塞入 Theme。

### 3.1 当前已登记的 `theme_type_variation`（`pixel_ui_theme.tres`）

| 变体名 | 基类型 | 用途 |
|--------|--------|------|
| `MainCard` | `PanelContainer` | 主菜单 / 选角等中央卡片面板（九宫格 `tile_0031`） |
| `BannerPanel` | `PanelContainer` | `title_banner` 中间条幅背景（`tile_0057`） |
| `PanelPrimary` | `PanelContainer` | 通用信息面板；`tile_0001` 九宫格 |
| `PanelEmphasis` | `PanelContainer` | HUD 底部主条等；`tile_0031` 九宫格 |
| `PanelRound` | `PanelContainer` | 圆形外框；`tile_0017` 九宫格 |
| `PanelInset` | `PanelContainer` | 内层嵌入；`tile_0021` 九宫格 |
| `PanelPopup` | `PanelContainer` | 弹窗面板；`tile_0031` 九宫格 |
| `ButtonAccent` | `Button` | 重点确认按钮（如下一波确认） |
| `ButtonMiniAccent` | `Button` | 小强调按钮（升级 ▲）；`tile_0001` / `0017` / `0031` 三态 |
| `ButtonMedium` | `Button` | 中字号按钮（24） |
| `Label_12` | `Label` | **12**：角标、辅助信息（`outline_size=1`） |
| `Label_16` | `Label` | **16** |
| `Label_20` | `Label` | **20** |
| `Label_28` | `Label` | **28** |
| `Label_36` | `Label` | **36**：标题、HUD 主文案等 |
| `FloatTextDefault` | `Label` | 通用飘字；`Nightgazer13`、30px、描边 6 |
| `FloatTextDamage` | `Label` | 伤害飘字；`damage_font`（Minecraft）、30px、描边 6；着色靠 `modulate` |
| `FloatTextHeal` | `Label` | 治疗飘字；同伤害字体；着色靠 `modulate` / 动画轨道 |
| `FloatTextExp` | `Label` | 经验飘字；`Nightgazer13`、30px、描边 10、银灰字色 |
| `FloatTextLevelUp` | `Label` | 升级飘字；`Nightgazer13`、36px、描边 6、黄字色 |

新增同类 UI 时优先**复用上表**；确需新语义再增变体，并同步更新本表。

### 3.2 中文别名（仅文档展示）

> 这些中文名仅用于沟通与文档，不写入 `theme_type_variation`。  
> 场景和主题资源里始终使用英文键名，避免编码/工具链问题。

| 英文键名 | 中文称呼（文档别名） |
|--------|-------------------|
| `MainCard` | 主卡片 |
| `BannerPanel` | 标题条面板 |
| `PanelPrimary` | 通用信息面板 |
| `PanelEmphasis` | 强调主面板 |
| `PanelRound` | 圆形外框面板 |
| `PanelInset` | 内嵌面板 |
| `PanelPopup` | 弹窗面板 |
| `ButtonAccent` | 强调按钮 |
| `ButtonMiniAccent` | 小强调按钮 |
| `ButtonMedium` | 中号按钮 |
| `Label_12` | 12px 文本 |
| `Label_16` | 16px 文本 |
| `Label_20` | 20px 文本 |
| `Label_28` | 28px 文本 |
| `Label_36` | 36px 文本 |
| `FloatTextDefault` | 通用飘字 |
| `FloatTextDamage` | 伤害飘字 |
| `FloatTextHeal` | 治疗飘字 |
| `FloatTextExp` | 经验飘字 |
| `FloatTextLevelUp` | 升级飘字 |

## 4. 场景实现约束

- 禁止在按钮节点重复声明：
  - `theme_override_styles/normal/hover/pressed/focus`
  - `theme_override_font_sizes/font_size`
  - `theme_override_colors/font_color`
  除非是临时调试，并在合并前回收至 Theme。
- Label 默认必须走 Theme；禁止在脚本中通过 `add_theme_*_override` 控制 Label 样式。
- **例外**：[`FloatTextInstance.setup`](../src/framework/vfx/float_text/float_text_instance.gd) 在传入 `font_size > 0` 时，允许对飘字 `Label` 调用 `add_theme_font_size_override("font_size", …)`（动态字号需求）；其它界面 `Label` 仍禁止脚本改样式。
- Label 的局部特殊样式仅允许使用场景内 `theme_override_*`，并在需求确认后再加。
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

## 7. 添加 `theme_type_variation` 流程（Godot 编辑器）

目标：在**不复制整份 Theme**的前提下，为同一类控件（如 `Label` / `Button`）增加「语义档位」（如标题字、HUD 小字、危险按钮）。

### 7.1 在 `pixel_ui_theme.tres` 里新建变体

1. 在 FileSystem 中双击打开 `res://src/ui/theme/pixel_ui_theme.tres`，确保底部出现 **主题（Theme）** 编辑面板。
2. **入口（Godot 4.6）**：顶栏 **「类型」** 下拉框（显示 `Button` / `Label` 等）右侧有一组小按钮，其中 **带 `+` 的按钮** 用于 **添加类型 / 类型变体**；点击后按向导填写即可。（另：**铅笔/信息 `I`** 多用于重命名当前类型；**垃圾桶** 用于从主题中移除当前选中类型或变体。）
3. 在弹出对话框中选择 **类型变体（Type Variation）** / 等价选项（不要误选成与内置控件完全无关的新类型）：输入 **变体名称**（如 `Label_16`、`PanelPrimary`、`ButtonAccent`），**基类型（Base Type）** 必须与将来挂变体的 **控件类型一致**——给 **`Label` 节点**用的变体（如 `Label_20`）选 **`Label`**；给 **`Button` 节点**用的变体（如 `ButtonAccent`）选 **`Button`**。不要出现「名字叫 Label 变体、基础类型却填 Button」的错配，否则场景里 `theme_type_variation` 可能不生效或表现异常。创建后若需修改，可在主题编辑器 **扳手图标** 一页中的 **基础类型** 处改回正确值并确认保存。
4. 将主题编辑器顶栏 **「类型」** 切换为刚创建的变体名（此时继承的是所选基类型的主题键，只是样式条目挂在变体名下）。
5. 在变体下 **只填与基线不同的项**（常见：`Font Sizes → font_size`、`Colors → font_color`、`Constants → outline_size` 等）。**未在变体中覆盖的项**会继续使用基线 `Label` / `Button` 的配置。
6. **保存** `pixel_ui_theme.tres`（Ctrl+S）。

### 7.2 在场景里挂上变体

1. 选中目标 `Label` 或 `Button`（父节点需已挂载或继承到 `pixel_ui_theme.tres`）。
2. 在 Inspector 中找到 **Theme Overrides** → **Theme Type Variation**（`theme_type_variation`）。
3. 填入 **与主题里完全一致的变体名**（如 `Label_28`）。留空则使用基线 `Label` / `Button`。

### 7.3 子场景单独打开时 Inspector 显示「Theme 为空」

- 节点 **Theme** 为 **`<空>`** 通常表示「本节点未直接指定 Theme」，样式会沿父链 **继承**；并**不**代表一定错误。
- **但若你单独打开某个 `.tscn` 组件**（例如技能按钮），场景根到该节点之间**没有任何祖先挂了 `pixel_ui_theme.tres`**，则 **`theme_type_variation`（如 `Label_12`）在主题里根本解析不到**，改 `pixel_ui_theme.tres` 里的变体在 **2D 视口 / 子场景编辑** 下也可能看不出字号变化。
- **推荐**：在**会用到变体的组件根节点**（`Control` 子类）上**再挂一次**同一份 `pixel_ui_theme.tres`（同一资源引用即可，不是复制 Theme）。这样在子场景里编辑也能与战斗 HUD 内表现一致；运行时与父级 Theme 为同文件时行为一致。

### 7.4 验收与约束

- 运行场景目测；若不变，检查父级是否挂了 Theme、变体名是否拼写一致、是否被节点上的 `theme_override_*` 盖住。
- 仍遵守第 2 节命名：**`Label` 用 `Label_<字号>`**；`Button`/`Panel` 等用**语义名**，禁止 `HomeMenuTitle` 这类按页面起名。
- 能用变体解决的，**不要**在脚本里 `add_theme_*_override`（**飘字动态字号**见第 4 节例外）。

## 8. 主题覆盖审计（已知例外与缺口）

以下经代码库检索（`src/` 下 `.tscn` / 自动加载 / 插件），**不属于**或**未完全纳入**与 `pixel_ui_theme.tres` 一致的屏幕 UI 规范：

| 区域 | 说明 |
|------|------|
| **`src/ui/` 内屏幕 UI** | `battle_hud`、`home_menu`、`hero_select`、`ShadowTextButton`、`title_banner`、HUD 子组件、`overhead_health_bar` 等均已对根 `Control` 显式挂主题；与项目级 `theme/custom` 双保险。 |
| **`src/framework/vfx/float_text/*.tscn`** | 飘字为 `Node2D` + `Label`，已挂 **`pixel_ui_theme.tres`**，使用 **`FloatText*`** 变体（见 3.1）；与 HUD 共用主题资源文件，着色仍以 **`modulate` / 动画** 为主。 |
| **`addons/excel_update/plugin.gd`** | 编辑器插件内动态创建 `AcceptDialog` / `TextEdit`，**不经过**游戏运行时场景树；可走引擎默认或后续在 `_enter_tree` 里 `theme = preload(pixel_ui_theme)`（仅影响编辑器弹窗）。 |
| **`SpellBar` 根 `PanelContainer`** | 已挂 Theme，但**未**设 `theme_type_variation`；主题内也未单独配置基类型 `PanelContainer` 的 `styles/panel`，表现接近无面板底图（作布局容器）。若需要与 `PanelPrimary` 一致的外框，在场景根上设 `theme_type_variation = &"PanelPrimary"` 即可。 |
| **`ButtonAccent` 等仅改字号/颜色的变体** | 未覆盖 `styles/*` 时继承基类 `Button` 的 `StyleBoxTexture` 三态，属预期。 |

新增界面时：优先挂 `theme_type_variation`；若节点链上始终没有 Theme，先查是否应依赖 **`theme/custom`**，再查是否忘记在子场景根引用 `pixel_ui_theme.tres`。
