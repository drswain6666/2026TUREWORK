## 打击效果资源 (Hit Effect Data)
## 定义一次攻击命中后的表现参数，包括震动、粒子、音效和物理推力。
class_name HitEffectData
extends Resource

@export_group("Visual Feedback")
## 震动强度：画面/实体的抖动像素值。
@export var shake_intensity: float = 4.0
## 震动持续时间。
@export var shake_duration: float = 0.12
## 闪白持续时间：Shader 闪白的长度。
@export var hit_flash_duration: float = 0.12

@export_group("VFX")
## 是否覆盖实体的默认粒子。
@export var override_particles: bool = false
## 指定的受击粒子预制体 (PackedScene)。
@export var hit_particle_scene: PackedScene

@export_group("Physics")
## 基础推力强度：作用于目标的冲量大小。
@export var knockback_force: float = 100.0
## 僵直时间：受到推力后目标无法自由移动的时间（秒）。
@export var stun_duration: float = 0.2
