## 显示当前地图感染度（场上怪物 corruption 之和）；文案与数值均在 TitleLabel。
extends Control

@onready var title_label: Label = $TitleLabel


func _ready() -> void:
	if not ProgressionEventBus.map_corruption_changed.is_connected(_on_map_corruption_changed):
		ProgressionEventBus.map_corruption_changed.connect(_on_map_corruption_changed)
	_on_map_corruption_changed(0.0)


func _exit_tree() -> void:
	if ProgressionEventBus.map_corruption_changed.is_connected(_on_map_corruption_changed):
		ProgressionEventBus.map_corruption_changed.disconnect(_on_map_corruption_changed)


func _on_map_corruption_changed(new_total: float) -> void:
	if title_label:
		title_label.text = "感染度：%.1f" % new_total
