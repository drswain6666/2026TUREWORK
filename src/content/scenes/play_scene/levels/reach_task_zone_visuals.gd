## 接收 [signal LevelTaskManager.reach_zone_visuals_updated]，在地图上显示所有未完成到达点的范围圈与圈内计时环。
class_name ReachTaskZoneVisuals
extends Node2D

const _ZONE_SCENE: PackedScene = preload("res://src/content/scenes/play_scene/levels/reach_task_zone_location_preview.tscn")

var _markers: Array[ReachTaskZoneLocationPreview] = []


func set_zone_states(zones: Array) -> void:
	var need: int = zones.size()
	while _markers.size() < need:
		var node: Node = _ZONE_SCENE.instantiate()
		var m: ReachTaskZoneLocationPreview = node as ReachTaskZoneLocationPreview
		if m == null:
			node.queue_free()
			push_error("[ReachTaskZoneVisuals] reach_task_zone_location_preview.tscn root must be ReachTaskZoneLocationPreview")
			break
		add_child(node)
		_markers.append(m)
	for i in range(_markers.size()):
		var show_m: bool = i < need
		_markers[i].visible = show_m
		if show_m:
			var zv: Variant = zones[i]
			if zv is Dictionary:
				_markers[i].apply_state(zv as Dictionary)
