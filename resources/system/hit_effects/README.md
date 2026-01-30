# 受击效果预设 (Hit Effect Presets)

本目录存放 [HitEffectData](res://src/framework/resources/hit_effect_data.gd) 的预设资源，用于统一受击时的震动、闪白、击退与僵直。

**架构说明**：受击效果（含击退）在技能侧通过 **HitEffectComponent** 可配置。技能挂载 HitEffectComponent 并设置 `hit_effect_data` 为下表预设或自定义资源；不配置时 Spawner 自动使用 `standard_hit`。

| 文件 | 用途 |
|------|------|
| **standard_hit.tres** | 默认普攻/小怪受击反馈。技能不配置 HitEffectComponent 或 `hit_effect_data` 为空时由 Spawner 自动使用。 |
| **heavy_hit.tres** | 重击/技能受击反馈。更强震动、击退与可选僵直，在技能的 HitEffectComponent 上显式引用。 |

需要自定义受击表现时，可新建 `.tres` 继承 HitEffectData，或在上述预设基础上复制修改。
