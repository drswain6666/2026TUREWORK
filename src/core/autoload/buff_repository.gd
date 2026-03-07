extends Node

const BUFF_RESOURCE_DIR: String = "res://resources/stats/buffs"

var _buff_cache: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	_buff_cache.clear()
	var dir := DirAccess.open(BUFF_RESOURCE_DIR)
	if dir == null:
		push_warning("[BuffRepository] Buff 目录不存在: %s" % BUFF_RESOURCE_DIR)
		return
	_scan_dir_recursive(BUFF_RESOURCE_DIR)


func has_buff(buff_id: StringName) -> bool:
	return _buff_cache.has(buff_id)


func get_buff_data(buff_id: StringName) -> BuffData:
	var data := _buff_cache.get(buff_id, null) as BuffData
	if data == null:
		return null
	return data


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
