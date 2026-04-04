## 宝箱刷新计划（由 level_chest_schedule 表写入 LevelConfig）
class_name ChestSpawnScheduleConfig
extends Resource

enum TimeMode {
	FIXED_TIME = 0,
	INTERVAL = 1,
}

enum SpawnMode {
	FIXED = 0,
	PROBABILITY = 1,
}

@export var schedule_id: int = 0
## 英文逗号分隔的 point_id，对应 configured_chest_spawn_points
@export var spawn_point_ids: String = ""
@export var time_mode: TimeMode = TimeMode.FIXED_TIME
@export var time_value: float = 0.0
@export var spawn_mode: SpawnMode = SpawnMode.FIXED
@export var probability: float = 1.0
@export var chest_scene_path: String = ""


func is_valid_config() -> bool:
	return schedule_id > 0 and not chest_scene_path.strip_edges().is_empty()


func parse_spawn_point_id_list() -> PackedStringArray:
	var raw: String = spawn_point_ids.strip_edges()
	if raw.is_empty():
		return PackedStringArray()
	var parts: PackedStringArray = PackedStringArray()
	for seg: String in raw.split(",", false):
		var t: String = seg.strip_edges()
		if not t.is_empty():
			parts.append(t)
	return parts
