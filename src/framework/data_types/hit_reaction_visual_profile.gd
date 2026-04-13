## 命中分档视觉配置 (Hit Reaction Visual Profile)
## 按 LIGHT / MEDIUM / HEAVY 映射实体本地受击反馈（闪白时长、局部抖动）。
class_name HitReactionVisualProfile
extends Resource

const _TIER_MEDIUM: int = 2
const _TIER_HEAVY: int = 3


@export_group("轻击")
@export_range(0.0, 64.0, 0.1) var 轻击抖动强度: float = 4.0
@export_range(0.0, 1.0, 0.01) var 轻击抖动时长秒: float = 0.1
@export_range(0.0, 1.0, 0.01) var 轻击闪白时长秒: float = 0.1

@export_group("中击")
@export_range(0.0, 64.0, 0.1) var 中击抖动强度: float = 9.0
@export_range(0.0, 1.0, 0.01) var 中击抖动时长秒: float = 0.14
@export_range(0.0, 1.0, 0.01) var 中击闪白时长秒: float = 0.14

@export_group("重击")
@export_range(0.0, 64.0, 0.1) var 重击抖动强度: float = 12.0
@export_range(0.0, 1.0, 0.01) var 重击抖动时长秒: float = 0.2
@export_range(0.0, 1.0, 0.01) var 重击闪白时长秒: float = 0.15


func get_shake_intensity(reaction_tier: int) -> float:
	match reaction_tier:
		_TIER_MEDIUM:
			return 中击抖动强度
		_TIER_HEAVY:
			return 重击抖动强度
		_:
			return 轻击抖动强度


func get_shake_duration(reaction_tier: int) -> float:
	match reaction_tier:
		_TIER_MEDIUM:
			return 中击抖动时长秒
		_TIER_HEAVY:
			return 重击抖动时长秒
		_:
			return 轻击抖动时长秒


func get_flash_duration(reaction_tier: int) -> float:
	match reaction_tier:
		_TIER_MEDIUM:
			return 中击闪白时长秒
		_TIER_HEAVY:
			return 重击闪白时长秒
		_:
			return 轻击闪白时长秒
