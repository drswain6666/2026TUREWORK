## Item stats repository.
##
## Runtime authority is the explicit ItemRuntimeCatalog plus the referenced
## item/equipment/consumable `.tres` resources.
extends Node

const ITEM_DATA_SCRIPT: Script = preload("res://src/framework/items/item_data.gd")
const EQUIPMENT_DATA_SCRIPT: Script = preload("res://src/framework/items/equipment_data.gd")
const CONSUMABLE_DATA_SCRIPT: Script = preload("res://src/framework/items/consumable_data.gd")
const _ITEM_CATALOG_SCRIPT: Script = preload("res://src/framework/stats/item_runtime_catalog.gd")
const _ITEM_ENTRY_SCRIPT: Script = preload("res://src/framework/stats/item_runtime_entry.gd")
const _DROP_PACKAGE_SCRIPT: Script = preload("res://src/framework/items/drop_package_data.gd")
const _MONSTER_DROP_CATALOG_SCRIPT: Script = preload("res://src/framework/stats/monster_drop_catalog.gd")
const _MONSTER_DROP_LINK_SCRIPT: Script = preload("res://src/framework/stats/monster_drop_link_entry.gd")

const ITEM_CATALOG_PATH: String = "res://resources/stats/items/item_runtime_catalog.tres"
const MONSTER_DROP_CATALOG_PATH: String = "res://resources/stats/enemies/monster_drop_catalog.tres"
const WORLD_DROP_CONFIG_PATH: String = "res://resources/stats/world_drop_config.tres"
const _WORLD_DROP_SCRIPT: Script = preload("res://src/framework/stats/world_drop_config.gd")
const _FALLBACK_DROP_SCATTER_ATTEMPTS: int = 8
const _FALLBACK_DROP_RADIUS_MIN: float = 40.0
const _FALLBACK_DROP_RADIUS_MAX: float = 100.0
const _FALLBACK_DROP_CLEARANCE_RADIUS: float = 14.0

var _item_cache: Dictionary = {}
var _equipment_cache: Dictionary = {}
var _consumable_cache: Dictionary = {}
var _world_drop_scatter_attempts: int = _FALLBACK_DROP_SCATTER_ATTEMPTS
var _world_drop_radius_min: float = _FALLBACK_DROP_RADIUS_MIN
var _world_drop_radius_max: float = _FALLBACK_DROP_RADIUS_MAX
var _world_drop_clearance_radius: float = _FALLBACK_DROP_CLEARANCE_RADIUS
var _items_catalog_accessible: bool = false
var _drop_package_cache: Dictionary = {}
var _monster_to_packages: Dictionary = {}


func _ready() -> void:
	reload()


func is_items_catalog_accessible() -> bool:
	return _items_catalog_accessible


func ensure_items_catalog_ready() -> bool:
	if _items_catalog_accessible:
		return true
	reload()
	return _items_catalog_accessible


func get_world_drop_scatter_attempts() -> int:
	return _world_drop_scatter_attempts


func get_world_drop_radius_min() -> float:
	return _world_drop_radius_min


func get_world_drop_radius_max() -> float:
	return _world_drop_radius_max


func get_world_drop_clearance_radius() -> float:
	return _world_drop_clearance_radius


func reload() -> void:
	_item_cache.clear()
	_equipment_cache.clear()
	_consumable_cache.clear()
	_drop_package_cache.clear()
	_monster_to_packages.clear()
	_world_drop_scatter_attempts = _FALLBACK_DROP_SCATTER_ATTEMPTS
	_world_drop_radius_min = _FALLBACK_DROP_RADIUS_MIN
	_world_drop_radius_max = _FALLBACK_DROP_RADIUS_MAX
	_world_drop_clearance_radius = _FALLBACK_DROP_CLEARANCE_RADIUS
	_items_catalog_accessible = false

	if not ResourceLoader.exists(ITEM_CATALOG_PATH):
		push_warning("[ItemRepository] Missing ItemRuntimeCatalog: %s" % ITEM_CATALOG_PATH)
		_load_world_drop_config(WORLD_DROP_CONFIG_PATH)
		_load_drop_system()
		return

	var catalog: Resource = load(ITEM_CATALOG_PATH) as Resource
	if catalog == null or catalog.get_script() != _ITEM_CATALOG_SCRIPT:
		push_warning("[ItemRepository] Invalid ItemRuntimeCatalog: %s" % ITEM_CATALOG_PATH)
		_load_world_drop_config(WORLD_DROP_CONFIG_PATH)
		_load_drop_system()
		return

	var world_drop_config_path: String = String(catalog.get("world_drop_config_path")).strip_edges()
	if world_drop_config_path.is_empty():
		world_drop_config_path = WORLD_DROP_CONFIG_PATH
	_load_world_drop_config(world_drop_config_path)
	_load_catalog_entries(catalog.get("item_entries"), ITEM_DATA_SCRIPT, _item_cache, "ItemData")
	_load_catalog_entries(catalog.get("equipment_entries"), EQUIPMENT_DATA_SCRIPT, _equipment_cache, "EquipmentData")
	_load_catalog_entries(catalog.get("consumable_entries"), CONSUMABLE_DATA_SCRIPT, _consumable_cache, "ConsumableData")
	_items_catalog_accessible = true
	_load_drop_system()


func get_drop_package_data(package_id: int) -> Resource:
	return _drop_package_cache.get(package_id, null) as Resource


func get_drop_package_ids_for_monster(monster_id: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var raw: Variant = _monster_to_packages.get(monster_id)
	if raw is Array:
		for x: Variant in raw as Array:
			var pid: int = int(x)
			if pid > 0:
				out.append(pid)
	return out


func _load_drop_system() -> void:
	var drop_dir_path: String = "res://resources/stats/items/drop_packages"
	var da: DirAccess = DirAccess.open(drop_dir_path)
	if da:
		da.list_dir_begin()
		var fn: String = da.get_next()
		while fn != "":
			if not da.current_is_dir() and fn.ends_with(".tres"):
				var full: String = drop_dir_path + "/" + fn
				var res: Resource = load(full) as Resource
				if res != null and res.get_script() == _DROP_PACKAGE_SCRIPT:
					var pid: int = int(res.get("package_id"))
					if pid > 0:
						_drop_package_cache[pid] = res
			fn = da.get_next()
	if not ResourceLoader.exists(MONSTER_DROP_CATALOG_PATH):
		return
	var cat: Resource = load(MONSTER_DROP_CATALOG_PATH) as Resource
	if cat == null or cat.get_script() != _MONSTER_DROP_CATALOG_SCRIPT:
		return
	var ents: Variant = cat.get("entries")
	if not (ents is Array):
		return
	for e: Variant in ents as Array:
		if e == null or not (e is Resource):
			continue
		var er: Resource = e as Resource
		if er.get_script() != _MONSTER_DROP_LINK_SCRIPT:
			continue
		var mid: int = int(er.get("monster_id"))
		var pkg: int = int(er.get("package_id"))
		if mid <= 0 or pkg <= 0:
			continue
		if not _monster_to_packages.has(mid):
			_monster_to_packages[mid] = []
		(_monster_to_packages[mid] as Array).append(pkg)


func has_item(item_id: StringName) -> bool:
	return _item_cache.has(item_id)


func get_item_data(item_id: StringName) -> Resource:
	return _item_cache.get(item_id, null) as Resource


func get_equipment_data(item_id: StringName) -> Resource:
	return _equipment_cache.get(item_id, null) as Resource


func get_consumable_data(item_id: StringName) -> Resource:
	return _consumable_cache.get(item_id, null) as Resource


func _load_catalog_entries(raw_entries: Variant, expected_script: Script, target_cache: Dictionary, label: String) -> void:
	if not (raw_entries is Array):
		return

	for entry in raw_entries as Array:
		if entry == null or not (entry is Resource):
			continue
		var er: Resource = entry as Resource
		if er.get_script() != _ITEM_ENTRY_SCRIPT:
			continue

		var declared_item_id: StringName = StringName(String(er.get("item_id")).strip_edges())
		var data_path: String = String(er.get("data_path")).strip_edges()
		if declared_item_id == &"" or data_path.is_empty():
			push_warning("[ItemRepository] %s catalog entry missing item_id/data_path" % label)
			continue
		if not ResourceLoader.exists(data_path):
			push_warning("[ItemRepository] Missing %s resource: %s" % [label, data_path])
			continue

		var res: Resource = load(data_path) as Resource
		if res == null or res.get_script() != expected_script:
			push_warning("[ItemRepository] Expected %s at: %s" % [label, data_path])
			continue

		var resolved_item_id: StringName = res.get("item_id") as StringName
		if resolved_item_id == &"":
			resolved_item_id = declared_item_id
		if declared_item_id != resolved_item_id:
			push_warning(
				"[ItemRepository] %s catalog item_id mismatch: catalog=%s resource=%s path=%s"
				% [label, String(declared_item_id), String(resolved_item_id), data_path]
			)
		if target_cache.has(resolved_item_id):
			push_warning("[ItemRepository] Duplicate item_id (%s): %s" % [label, String(resolved_item_id)])
			continue

		target_cache[resolved_item_id] = res


func _load_world_drop_config(config_path: String) -> void:
	if config_path.is_empty() or not ResourceLoader.exists(config_path):
		return

	var res: Resource = load(config_path) as Resource
	if res == null or res.get_script() != _WORLD_DROP_SCRIPT:
		push_warning("[ItemRepository] Invalid WorldDropConfig: %s" % config_path)
		return

	var scatter_v: Variant = res.get("drop_scatter_attempts")
	match typeof(scatter_v):
		TYPE_INT:
			_world_drop_scatter_attempts = scatter_v as int
		TYPE_FLOAT:
			_world_drop_scatter_attempts = int(scatter_v as float)
		_:
			if typeof(scatter_v) != TYPE_NIL:
				push_warning("[ItemRepository] Invalid WorldDropConfig.drop_scatter_attempts; keeping fallback %d." % _FALLBACK_DROP_SCATTER_ATTEMPTS)

	var rmin_v: Variant = res.get("drop_radius_min")
	if typeof(rmin_v) in [TYPE_FLOAT, TYPE_INT]:
		_world_drop_radius_min = float(rmin_v)
	elif typeof(rmin_v) != TYPE_NIL:
		push_warning("[ItemRepository] Invalid WorldDropConfig.drop_radius_min; keeping fallback.")

	var rmax_v: Variant = res.get("drop_radius_max")
	if typeof(rmax_v) in [TYPE_FLOAT, TYPE_INT]:
		_world_drop_radius_max = float(rmax_v)
	elif typeof(rmax_v) != TYPE_NIL:
		push_warning("[ItemRepository] Invalid WorldDropConfig.drop_radius_max; keeping fallback.")

	var clr_v: Variant = res.get("drop_clearance_radius")
	if typeof(clr_v) in [TYPE_FLOAT, TYPE_INT]:
		_world_drop_clearance_radius = float(clr_v)
	elif typeof(clr_v) != TYPE_NIL:
		push_warning("[ItemRepository] Invalid WorldDropConfig.drop_clearance_radius; keeping fallback.")

