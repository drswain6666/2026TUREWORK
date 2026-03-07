## 波次配置 (Wave Config)
##
## 单波次独立规则入口。
## [br]每个波次必须配置：
## [br]• 生存时长
## [br]• 刷怪点来源（手动点位ID，推荐）
## [br]• 时间轴模式（固定间隔 / 自定义时间轴）
class_name WaveConfig
extends Resource

## 波次时间轴模式
enum TimelineMode {
	## 固定间隔模式：每隔 fixed_interval_seconds 触发一次批次刷新。
	FIXED_INTERVAL = 0,
	## 自定义时间轴模式：严格按 custom_timeline_batches 的触发时间顺序刷新。
	CUSTOM_TIMELINE = 1
}

## 波次序号（从 1 开始）
@export var wave_index: int = 1

## 本波生存时长，时间到立即结束并清场
@export var survival_duration_seconds: float = 30.0

@export_group("时间轴模式")
## 波次时间轴模式
@export var timeline_mode: TimelineMode = TimelineMode.FIXED_INTERVAL
## 固定间隔模式：批次刷新间隔（秒）
@export var fixed_interval_seconds: float = 5.0
## 固定间隔模式：刷新总次数（>0 强制使用；<=0 自动按 生存时长/间隔 计算）
@export var fixed_interval_spawn_count: int = -1
## 固定间隔模式：循环批次列表
@export var fixed_interval_batches: Array[BatchConfig] = []
## 自定义时间轴模式：按 trigger_time_seconds 升序
@export var custom_timeline_batches: Array[BatchConfig] = []


## 按当前时间轴模式返回对应批次列表。
func get_batches_for_mode() -> Array[BatchConfig]:
	if timeline_mode == TimelineMode.CUSTOM_TIMELINE:
		return custom_timeline_batches
	return fixed_interval_batches


## 波次配置合法性校验：
## [br]• 基础字段有效
## [br]• 固定间隔模式需有循环批次列表
## [br]• 自定义时间轴模式需按 trigger_time_seconds 升序
func is_valid_config() -> bool:
	if wave_index <= 0:
		return false
	if survival_duration_seconds <= 0.0:
		return false

	if timeline_mode == TimelineMode.FIXED_INTERVAL:
		if fixed_interval_seconds <= 0.0:
			return false
		if fixed_interval_spawn_count == 0:
			return false
		if fixed_interval_batches.is_empty():
			return false
		for batch: BatchConfig in fixed_interval_batches:
			if not batch or not batch.is_valid_config():
				return false
	else:
		if custom_timeline_batches.is_empty():
			return false
		var last_time: float = -1.0
		for batch: BatchConfig in custom_timeline_batches:
			if not batch or not batch.is_valid_config():
				return false
			if batch.trigger_time_seconds < last_time:
				return false
			last_time = batch.trigger_time_seconds
	return true
