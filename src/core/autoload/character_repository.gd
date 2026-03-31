## 角色配置仓库（CharacterRepository）
##
## 运行时权威：扫 [CharacterStats]（[member CHARACTERS_STATS_DIR]）+ [GlobalGameplayConfig]（[member GLOBAL_GAMEPLAY_CONFIG_PATH]）。
## [br]按 [member CharacterStats.profession_id]（与选角 hero_id 一致）解析 [member CharacterStats.character_scene_path]；**不读** characters_db.json。
extends Node

const CHARACTERS_STATS_DIR: String = "res://resources/stats/characters"
const GLOBAL_GAMEPLAY_CONFIG_PATH: String = "res://resources/stats/global_gameplay_config.tres"
const _GLOBAL_GAMEPLAY_SCRIPT: Script = preload("res://src/framework/stats/global_gameplay_config.gd")
## 表缺失或字段不全时的保底（与 bootstrap 默认一致；正常应走 .tres）
const _FALLBACK_PICKUP_RANGE: float = 80.0
const _FALLBACK_MOVE_TARGET_TOLERANCE: float = 56.0

## key=小写 profession_name，value=character_scene_path
var _hero_id_to_scene_path: Dictionary = {}
## 避免每次选角 [method get_hero_packed_scene] 都 [code]load[/code] 全量场景（Profiler 常见 ~100ms/次）。
var _hero_packed_scene_cache: Dictionary = {}
var _gameplay_pickup_range: float = _FALLBACK_PICKUP_RANGE
var _gameplay_move_target_tolerance: float = _FALLBACK_MOVE_TARGET_TOLERANCE


func _ready() -> void:
	reload()


## 地面拾取、走过去拾取判定距离（表字段 [code]gameplay_constants.pickup_range[/code]）。
## [br]战斗与 UI 玩法逻辑请使用 [GameplayFeel]；本方法仅供 [GameplayFeel] 与数据层使用。
func get_gameplay_pickup_range() -> float:
	return _gameplay_pickup_range


## 走过去拾取时，移动目标点与掉落物位置的允许偏差（[code]gameplay_constants.move_target_tolerance[/code]）。
## [br]玩法侧请使用 [GameplayFeel]。
func get_gameplay_move_target_tolerance() -> float:
	return _gameplay_move_target_tolerance


## 重建索引（扫描角色 .tres + 全局手感配置）。
func reload() -> void:
	_hero_id_to_scene_path.clear()
	_hero_packed_scene_cache.clear()
	_gameplay_pickup_range = _FALLBACK_PICKUP_RANGE
	_gameplay_move_target_tolerance = _FALLBACK_MOVE_TARGET_TOLERANCE

	if ResourceLoader.exists(GLOBAL_GAMEPLAY_CONFIG_PATH):
		var cfg_res: Resource = load(GLOBAL_GAMEPLAY_CONFIG_PATH) as Resource
		if cfg_res and cfg_res.get_script() == _GLOBAL_GAMEPLAY_SCRIPT:
			var pr: Variant = cfg_res.get("pickup_range")
			var mt: Variant = cfg_res.get("move_target_tolerance")
			if typeof(pr) in [TYPE_FLOAT, TYPE_INT]:
				_gameplay_pickup_range = float(pr)
			if typeof(mt) in [TYPE_FLOAT, TYPE_INT]:
				_gameplay_move_target_tolerance = float(mt)
		else:
			push_warning("[CharacterRepository] 非 GlobalGameplayConfig: %s" % GLOBAL_GAMEPLAY_CONFIG_PATH)
	else:
		push_warning("[CharacterRepository] 未找到: %s" % GLOBAL_GAMEPLAY_CONFIG_PATH)

	_scan_characters_dir(CHARACTERS_STATS_DIR)


func _scan_characters_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("[CharacterRepository] 目录不存在: %s" % path)
		return
	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if not entry_name.begins_with("."):
			var full: String = path.path_join(entry_name)
			if dir.current_is_dir():
				_scan_characters_dir(full)
			elif entry_name.ends_with(".tres"):
				_try_index_character_stats(full)
		entry_name = dir.get_next()
	dir.list_dir_end()


func _try_index_character_stats(res_path: String) -> void:
	var res: Resource = load(res_path)
	var ch: CharacterStats = res as CharacterStats
	if ch == null:
		return
	var pname: String = String(ch.profession_id).strip_edges()
	var scene_path: String = String(ch.character_scene_path).strip_edges()
	if pname.is_empty() or scene_path.is_empty():
		push_warning("[CharacterRepository] CharacterStats 缺少 profession_id 或 character_scene_path: %s" % res_path)
		return
	var key: String = pname.to_lower()
	if not _hero_id_to_scene_path.has(key):
		_hero_id_to_scene_path[key] = scene_path


## 是否登记了该 hero_id（大小写不敏感）。
func has_hero(hero_id: String) -> bool:
	return _hero_id_to_scene_path.has(hero_id.strip_edges().to_lower())


## 原始场景路径；无则空串。
func get_hero_scene_path(hero_id: String) -> String:
	var key: String = hero_id.strip_edges().to_lower()
	var path_variant: Variant = _hero_id_to_scene_path.get(key, "")
	return String(path_variant)


## 加载英雄 `PackedScene`；路径无效或资源类型不符时返回 null。
func get_hero_packed_scene(hero_id: String) -> PackedScene:
	var key: String = hero_id.strip_edges().to_lower()
	if _hero_packed_scene_cache.has(key):
		return _hero_packed_scene_cache[key] as PackedScene
	var path: String = get_hero_scene_path(hero_id)
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		push_warning("[CharacterRepository] 场景路径不存在: %s (hero=%s)" % [path, hero_id])
		return null
	var res: Resource = load(path)
	var scene := res as PackedScene
	if scene == null:
		push_warning("[CharacterRepository] 非 PackedScene: %s" % path)
		return null
	_hero_packed_scene_cache[key] = scene
	return scene
