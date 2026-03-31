## 打击效果资源 (Hit Effect Data)
## 定义一次攻击命中后的表现参数：震动、粒子、闪白与受击僵直等。
## 击退力度由技能 [AbilityStats.parameters]、[Hitbox.knockback_force] 或 Manifest 导出字段等玩法侧配置，不在此资源中声明。
## [br][br]本目录预设：[br]
## [br]• [code]standard_hit.tres[/code] 默认普攻/小怪受击反馈（Hitbox 未配置时自动使用）
## [br]• [code]heavy_hit.tres[/code] 重击/技能受击反馈（更强震动与僵直，需在技能上显式引用）
class_name HitEffectData
extends Resource

@export_group("视觉反馈")
## 震动强度：画面/实体的抖动像素值。
@export var shake_intensity: float = 4.0
## 震动持续时间。
@export var shake_duration: float = 0.12
## 闪白持续时间：Shader 闪白的长度。
@export var hit_flash_duration: float = 0.12

@export_group("特效")
## 是否覆盖实体的默认粒子。
@export var override_particles: bool = false
## 指定的受击粒子预制体 (PackedScene)。
@export var hit_particle_scene: PackedScene

@export_group("受击控制")
## 僵直时间：受击后目标无法自由移动的时间（秒）。
@export var stun_duration: float = 0
