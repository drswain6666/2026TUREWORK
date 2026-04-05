## 战斗 HUD 左上角任务提示：标题、小点进度详情、关卡数值进度（来自 [ProgressionEventBus.level_progress_changed]）。
class_name TaskHintPanel
extends PanelContainer

@onready var _title_label: Label = %TaskTitleLabel
@onready var _detail_label: Label = %TaskDetailLabel
@onready var _progress_label: Label = %LevelProgressLabel

var _level_progress: float = 0.0
var _has_progress_sample: bool = false


func _ready() -> void:
	visible = false
	_clear_labels()
	if not ProgressionEventBus.level_progress_changed.is_connected(_on_level_progress_changed):
		ProgressionEventBus.level_progress_changed.connect(_on_level_progress_changed)


func _exit_tree() -> void:
	if ProgressionEventBus.level_progress_changed.is_connected(_on_level_progress_changed):
		ProgressionEventBus.level_progress_changed.disconnect(_on_level_progress_changed)


func _on_level_progress_changed(new_value: float) -> void:
	_level_progress = new_value
	_has_progress_sample = true
	if visible:
		_apply_progress_label()


func set_task_hint(title: String, detail: String) -> void:
	visible = true
	if _title_label:
		_title_label.text = title
	if _detail_label:
		_detail_label.text = detail
	_apply_progress_label()


func clear_task_hint() -> void:
	visible = false
	_clear_labels()


func _clear_labels() -> void:
	if _title_label:
		_title_label.text = ""
	if _detail_label:
		_detail_label.text = ""
	if _progress_label:
		_progress_label.text = ""


func _apply_progress_label() -> void:
	if _progress_label == null:
		return
	if not _has_progress_sample:
		_progress_label.text = "关卡进度：--"
		return
	_progress_label.text = "关卡进度：%.2f" % _level_progress
