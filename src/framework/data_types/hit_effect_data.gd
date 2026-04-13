## 打击效果资源 (Hit Effect Data)
## 定义一次攻击命中的语义与受击控制参数。
## 击退力度由技能 [AbilityStats.parameters]、[Hitbox.knockback_force] 或 Manifest 导出字段等玩法侧配置，不在此资源中声明。
## [br][br]本目录预设：[br]
## [br]• [code]standard_hit.tres[/code] 默认普攻/小怪受击反馈（Hitbox 未配置时自动使用）
## [br]• [code]heavy_hit.tres[/code] 重击/技能受击反馈（更强震动，需在技能上显式引用）
class_name HitEffectData
extends Resource

enum ReactionTier {
	AUTO,
	LIGHT,
	MEDIUM,
	HEAVY,
}


@export_group("命中语义")
## 命中等级：供玩家等表现层将“命中事实”映射为不同级别的白闪 / 震屏 / 受击音。
## AUTO 为旧资源兼容值；迁移完成后应尽量写成显式 LIGHT / MEDIUM / HEAVY。
@export var reaction_tier: ReactionTier = ReactionTier.AUTO

@export_group("旧版兼容（勿调）")
## 旧版视觉参数：仅用于 AUTO 兼容推断和历史资源回放，编辑器中默认隐藏。
@export_storage var shake_intensity: float = 4.0
@export_storage var shake_duration: float = 0.12
@export_storage var hit_flash_duration: float = 0.12

@export_group("特效")
## 是否覆盖实体的默认粒子。
@export var override_particles: bool = false
## 指定的受击粒子预制体 (PackedScene)。
@export var hit_particle_scene: PackedScene

func resolve_effective_reaction_tier() -> int:
	if reaction_tier != ReactionTier.AUTO:
		return reaction_tier
	if shake_intensity >= 10.0:
		return ReactionTier.HEAVY
	if shake_intensity >= 7.0 or hit_flash_duration >= 0.13:
		return ReactionTier.MEDIUM
	return ReactionTier.LIGHT
