## 玩家受击反馈配置 (Character Hit Feedback Profile)
## 将命中等级映射为玩家专属的白闪、受击音与镜头震动参数。
class_name CharacterHitFeedbackProfile
extends Resource


@export_group("音效")
@export var 受击音效: AudioConfig
@export_range(0.0, 1.0, 0.01) var 音效冷却秒: float = 0.08

@export_group("闪白")
@export var 闪白颜色: Color = Color(1.0, 1.0, 1.0, 1.0)
@export_range(0.0, 1.0, 0.01) var 闪白亮起时长秒: float = 0.05
@export_range(0.0, 1.0, 0.01) var 闪白熄灭间隔秒: float = 0.03
@export_range(0, 8, 1) var 轻击闪白次数: int = 2
@export_range(0, 8, 1) var 中击闪白次数: int = 3
@export_range(0, 8, 1) var 重击闪白次数: int = 4

@export_group("镜头")
@export_range(0.0, 4.0, 0.05) var 轻击屏震倍率: float = 0.3
@export_range(0.0, 4.0, 0.05) var 中击屏震倍率: float = 0.55
@export_range(0.0, 4.0, 0.05) var 重击屏震倍率: float = 0.8
## 兼容旧资源字段：震屏已改为不做上限钳制。
@export_storage var 屏震强度上限: float = 10.0

@export_group("规则")
## DoT 等持续伤害常会置 suppress_hit_particles；为 true 时跳过玩家专属闪烁增强与屏震。
@export var 忽略持续伤害反馈: bool = true


func get_flash_count(reaction_tier: int) -> int:
	match reaction_tier:
		HitEffectData.ReactionTier.LIGHT:
			return 轻击闪白次数
		HitEffectData.ReactionTier.MEDIUM:
			return 中击闪白次数
		HitEffectData.ReactionTier.HEAVY:
			return 重击闪白次数
		_:
			return 轻击闪白次数


func get_camera_multiplier(reaction_tier: int) -> float:
	match reaction_tier:
		HitEffectData.ReactionTier.LIGHT:
			return 轻击屏震倍率
		HitEffectData.ReactionTier.MEDIUM:
			return 中击屏震倍率
		HitEffectData.ReactionTier.HEAVY:
			return 重击屏震倍率
		_:
			return 轻击屏震倍率
