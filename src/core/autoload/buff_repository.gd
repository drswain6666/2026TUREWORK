## Buff data repository.
##
## Runtime authority is the explicit BuffRuntimeCatalog plus the referenced
## BuffData `.tres` resources.
extends Node

const BUFF_CATALOG_PATH: String = "res://resources/stats/buffs/buff_runtime_catalog.tres"
const _BUFF_CATALOG_SCRIPT: Script = preload("res://src/framework/stats/buff_runtime_catalog.gd")
const _BUFF_ENTRY_SCRIPT: Script = preload("res://src/framework/stats/buff_runtime_entry.gd")

var _buff_cache: Dictionary = {}
var _prewarmed_vfx_keys: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	_buff_cache.clear()
	_prewarmed_vfx_keys.clear()

	if not ResourceLoader.exists(BUFF_CATALOG_PATH):
		push_warning("[BuffRepository] Missing BuffRuntimeCatalog: %s" % BUFF_CATALOG_PATH)
		return

	var catalog: Resource = load(BUFF_CATALOG_PATH) as Resource
	if catalog == null or catalog.get_script() != _BUFF_CATALOG_SCRIPT:
		push_warning("[BuffRepository] Invalid BuffRuntimeCatalog: %s" % BUFF_CATALOG_PATH)
		return

	_load_buff_entries(catalog.get("buff_entries"))
	if DisplayServer.get_name() != "headless":
		call_deferred("_prewarm_buff_vfx_scenes_async")


func has_buff(buff_id: StringName) -> bool:
	return _buff_cache.has(buff_id)


func get_buff_data(buff_id: StringName) -> BuffData:
	var data := _buff_cache.get(buff_id, null) as BuffData
	if data == null:
		return null
	return data


func _load_buff_entries(raw_entries: Variant) -> void:
	if not (raw_entries is Array):
		return

	for entry in raw_entries as Array:
		if entry == null or not (entry is Resource):
			continue
		var er: Resource = entry as Resource
		if er.get_script() != _BUFF_ENTRY_SCRIPT:
			continue

		var declared_buff_id: StringName = StringName(String(er.get("buff_id")).strip_edges())
		var data_path: String = String(er.get("data_path")).strip_edges()
		if declared_buff_id == &"" or data_path.is_empty():
			push_warning("[BuffRepository] BuffRuntimeEntry missing buff_id/data_path")
			continue
		if not ResourceLoader.exists(data_path):
			push_warning("[BuffRepository] Missing BuffData resource: %s" % data_path)
			continue

		var buff_data: BuffData = load(data_path) as BuffData
		if buff_data == null:
			push_warning("[BuffRepository] Expected BuffData: %s" % data_path)
			continue

		var resolved_buff_id: StringName = buff_data.buff_id
		if resolved_buff_id == &"":
			resolved_buff_id = declared_buff_id
		if declared_buff_id != resolved_buff_id:
			push_warning(
				"[BuffRepository] Buff catalog mismatch: catalog=%s resource=%s path=%s"
				% [String(declared_buff_id), String(resolved_buff_id), data_path]
			)
		if _buff_cache.has(resolved_buff_id):
			push_warning("[BuffRepository] Duplicate buff_id in catalog: %s" % String(resolved_buff_id))
			continue

		_buff_cache[resolved_buff_id] = buff_data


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

	await get_tree().process_frame
	await get_tree().process_frame

	for holder: Node in holders:
		if is_instance_valid(holder):
			holder.queue_free()


func _prewarm_particles_under(node: Node) -> void:
	if node is GPUParticles2D:
		var gpu: GPUParticles2D = node as GPUParticles2D
		gpu.emitting = true
		gpu.restart()
	elif node is CPUParticles2D:
		var cpu: CPUParticles2D = node as CPUParticles2D
		cpu.emitting = true
	for child: Node in node.get_children():
		_prewarm_particles_under(child)

