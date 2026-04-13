## 相机震屏基础配置（由 PlayScene 的 CameraShakeBridge 消费）。
class_name CameraShakeProfile
extends Resource

@export_group("全局倍率")
@export_range(0.1, 4.0, 0.01) var 强度倍率: float = 1.0
@export_storage var strength_scale: float:
	get:
		return 强度倍率
	set(value):
		强度倍率 = value

@export_range(0.1, 4.0, 0.01) var 时长倍率: float = 1.0
@export_storage var duration_scale: float:
	get:
		return 时长倍率
	set(value):
		时长倍率 = value

## 兼容旧资源字段：已不参与运行时钳制。
@export_storage var 最小强度: float = 0.0
@export_storage var min_strength: float:
	get:
		return 最小强度
	set(value):
		最小强度 = value

@export_storage var 最大强度: float = 0.0
@export_storage var max_strength: float:
	get:
		return 最大强度
	set(value):
		最大强度 = value

@export_storage var 最小时长秒: float = 0.0
@export_storage var min_duration: float:
	get:
		return 最小时长秒
	set(value):
		最小时长秒 = value

@export_storage var 最大时长秒: float = 0.0
@export_storage var max_duration: float:
	get:
		return 最大时长秒
	set(value):
		最大时长秒 = value

@export_group("震屏形态")
@export var 轴向比例: Vector2 = Vector2(1.2, 0.62)
@export_storage var axis_scale: Vector2:
	get:
		return 轴向比例
	set(value):
		轴向比例 = value

@export_range(1.0, 120.0, 0.5) var 震动频率Hz: float = 24.0
@export_storage var frequency_hz: float:
	get:
		return 震动频率Hz
	set(value):
		震动频率Hz = value


func remap_strength(raw_strength: float) -> float:
	if raw_strength <= 0.0:
		return 0.0
	return raw_strength * 强度倍率


func remap_duration(raw_duration: float) -> float:
	if raw_duration <= 0.0:
		return 0.0
	return raw_duration * 时长倍率
