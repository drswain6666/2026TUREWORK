## 角色配置仓库（CharacterRepository）
##
## 从 `characters_db.json` 读取职业表，按 `profession_name`（与选角 hero_id 一致）解析 `character_scene_path`，
## 供 PlayScene 等运行时加载英雄实体场景，避免在脚本中手写 match。
## [br]`characters_db.json` 的 `gameplay_constants` 段（来自 `tables/characters/character_gameplay_constants.xlsx`）提供全局角色玩法数值。
extends Node

const CHARACTERS_DB_PATH: String = "res://resources/luban_json/characters_db.json"
## 表缺失或字段不全时的保底（与 bootstrap 默认一致；正常应走表）
const _FALLBACK_PICKUP_RANGE: float = 80.0
const _FALLBACK_MOVE_TARGET_TOLERANCE: float = 56.0

## key=小写 profession_name，value=character_scene_path
var _hero_id_to_scene_path: Dictionary = {}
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


## 重建索引（读取 `professions` 顶层表，忽略按等级展开的行）。
func reload() -> void:
	_hero_id_to_scene_path.clear()
	_gameplay_pickup_range = _FALLBACK_PICKUP_RANGE
	_gameplay_move_target_tolerance = _FALLBACK_MOVE_TARGET_TOLERANCE

	if not FileAccess.file_exists(CHARACTERS_DB_PATH):
		push_warning("[CharacterRepository] 未找到: %s" % CHARACTERS_DB_PATH)
		return

	var json_text := FileAccess.get_file_as_string(CHARACTERS_DB_PATH)
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[CharacterRepository] JSON 根不是对象")
		return

	var root: Dictionary = parsed
	_apply_gameplay_constants(root.get("gameplay_constants", null))

	var professions_variant: Variant = root.get("professions", {})
	if typeof(professions_variant) != TYPE_DICTIONARY:
		return

	var professions: Dictionary = professions_variant
	for raw_key in professions.keys():
		var row_variant: Variant = professions.get(raw_key)
		if typeof(row_variant) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = row_variant
		var pname: String = String(row.get("profession_name", "")).strip_edges()
		var scene_path: String = String(row.get("character_scene_path", "")).strip_edges()
		if pname.is_empty() or scene_path.is_empty():
			continue
		var key: String = pname.to_lower()
		if not _hero_id_to_scene_path.has(key):
			_hero_id_to_scene_path[key] = scene_path


func _apply_gameplay_constants(raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var d: Dictionary = raw
	if d.has("pickup_range"):
		var pr: Variant = d["pickup_range"]
		if typeof(pr) in [TYPE_FLOAT, TYPE_INT]:
			_gameplay_pickup_range = float(pr)
	if d.has("move_target_tolerance"):
		var mt: Variant = d["move_target_tolerance"]
		if typeof(mt) in [TYPE_FLOAT, TYPE_INT]:
			_gameplay_move_target_tolerance = float(mt)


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
	return scene
