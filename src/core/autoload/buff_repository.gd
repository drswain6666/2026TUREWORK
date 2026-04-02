## Buff 数据仓库（BuffRepository）
##
## 运行时权威索引：`resources/stats/buffs/**/*.tres`（[BuffData]）。
## [br]这些 `.tres` 由 Luban 导表链路从 Excel 生成/同步；合并总表 `resources/luban_json/buff_db.json` 为中间产物（校验、工具、合并），**游戏内查询 Buff 定义以本仓库扫描结果为准**。
## [br]完整数据流见：`学习报告/系统指南/Buff配置数据流程文档.md`。
extends Node

const BUFF_RESOURCE_DIR: String = "res://resources/stats/buffs"

## key=buff_id, value=BuffData
var _buff_cache: Dictionary = {}

## 已预热过的 VFX 场景（resource_path 或实例 id 字符串），避免重复实例化。
var _prewarmed_vfx_keys: Dictionary = {}


func _ready() -> void:
	reload()


## 重建 Buff 索引（清缓存 -> 扫描目录 -> 入库）。
func reload() -> void:
	_buff_cache.clear()
	_prewarmed_vfx_keys.clear()
	var dir := DirAccess.open(BUFF_RESOURCE_DIR)
	if dir == null:
		push_warning("[BuffRepository] Buff 目录不存在: %s" % BUFF_RESOURCE_DIR)
		return
	_scan_dir_recursive(BUFF_RESOURCE_DIR)
	if DisplayServer.get_name() != "headless":
		call_deferred("_prewarm_buff_vfx_scenes_async")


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


## 首次 [method PackedScene.instantiate] 粒子/材质常会触发着色器编译导致卡顿；启动后异步预热所有 Buff 配置的 VFX 场景。
func _prewarm_buff_vfx_scenes_async() -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var to_warm: Array[PackedScene] = []
	for buff_id in _buff_cache:
		var data: BuffData = _buff_cache[buff_id] as BuffData
		if data == null:
			continue
		var packed: PackedScene = data.resolve_duration_vfx_packed_scene()
		if packed == null:
			continue
		var key: String = packed.resource_path
		if key.is_empty():
			key = "embedded:%d" % packed.get_instance_id()
		if _prewarmed_vfx_keys.has(key):
			continue
		_prewarmed_vfx_keys[key] = true
		to_warm.append(packed)

	if to_warm.is_empty():
		return
	var holders: Array[Node] = []
	for packed: PackedScene in to_warm:
		var root: Node = packed.instantiate()
		if root == null:
			continue
		add_child(root)
		root.visible = false
		_prewarm_particles_under(root)
		holders.append(root)
	# 同一批进树、共用两帧让 GPU 完成粒子/材质与纹理上传，避免逐个 await 拖长启动
	await get_tree().process_frame
	await get_tree().process_frame
	for h: Node in holders:
		if is_instance_valid(h):
			h.queue_free()


func _prewarm_particles_under(n: Node) -> void:
	if n is GPUParticles2D:
		var gpu: GPUParticles2D = n as GPUParticles2D
		gpu.emitting = true
		gpu.restart()
	elif n is CPUParticles2D:
		var cpu: CPUParticles2D = n as CPUParticles2D
		cpu.emitting = true
	for c: Node in n.get_children():
		_prewarm_particles_under(c)
