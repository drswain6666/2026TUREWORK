## Buff 数据仓库（BuffRepository）
##
## 运行时权威索引：`resources/stats/buffs/**/*.tres`（[BuffData]）。
## [br]这些 `.tres` 由 Luban 导表链路从 Excel 生成/同步；合并总表 `resources/luban_json/buff_db.json` 为中间产物（校验、工具、合并），**游戏内查询 Buff 定义以本仓库扫描结果为准**。
## [br]完整数据流见：`学习报告/系统指南/Buff配置数据流程文档.md`。
extends Node

const BUFF_RESOURCE_DIR: String = "res://resources/stats/buffs"

## key=buff_id, value=BuffData
var _buff_cache: Dictionary = {}


func _ready() -> void:
	reload()


## 重建 Buff 索引（清缓存 -> 扫描目录 -> 入库）。
func reload() -> void:
	_buff_cache.clear()
	var dir := DirAccess.open(BUFF_RESOURCE_DIR)
	if dir == null:
		push_warning("[BuffRepository] Buff 目录不存在: %s" % BUFF_RESOURCE_DIR)
		return
	_scan_dir_recursive(BUFF_RESOURCE_DIR)


## 是否存在指定 buff_id。
func has_buff(buff_id: StringName) -> bool:
	return _buff_cache.has(buff_id)


## 获取 BuffData；不存在时返回 null。
func get_buff_data(buff_id: StringName) -> BuffData:
	var data := _buff_cache.get(buff_id, null) as BuffData
	if data == null:
		return null
	return data


## 递归扫描目录，收集所有 .tres 并尝试索引为 BuffData。
func _scan_dir_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return

	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if entry_name.begins_with("."):
			entry_name = dir.get_next()
			continue
		var full_path := "%s/%s" % [path, entry_name]
		if dir.current_is_dir():
			_scan_dir_recursive(full_path)
		elif entry_name.ends_with(".tres"):
			_index_buff_resource(full_path)
		entry_name = dir.get_next()
	dir.list_dir_end()


## 将单个资源文件加入索引，处理非法/重复 buff_id。
func _index_buff_resource(path: String) -> void:
	var res := load(path)
	if not (res is BuffData):
		return
	var buff_data := res as BuffData
	if buff_data.buff_id.is_empty():
		push_warning("[BuffRepository] BuffData 缺少 buff_id: %s" % path)
		return
	if _buff_cache.has(buff_data.buff_id):
		push_warning("[BuffRepository] 重复 buff_id: %s (path=%s)" % [String(buff_data.buff_id), path])
		return
	_buff_cache[buff_data.buff_id] = buff_data
