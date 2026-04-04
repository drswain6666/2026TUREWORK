## 关卡进度运行时（可变状态）；数值后续由其他系统写入
class_name LevelProgressionRuntime
extends RefCounted

signal progress_changed(new_value: float)

var _progress: float = 0.0


func get_progress() -> float:
	return _progress


func set_progress(value: float) -> void:
	_progress = value
	progress_changed.emit(_progress)
	ProgressionEventBus.emit_level_progress_changed(_progress)


func add_progress(delta: float) -> void:
	set_progress(_progress + delta)
