## 物品数据仓库（ItemRepository）
##
## 运行时索引 [ItemData]、[EquipmentData]、[ConsumableData] 的 `.tres`（默认目录 [code]res://resources/stats/items[/code]）。
## [br][WorldDropConfig]（[member WORLD_DROP_CONFIG_PATH]）经本类加载；**散落/拾取手感**请由调用方走 [GameplayFeel]，勿在战斗脚本中直接读 [method get_world_drop_scatter_attempts] 等。
## [br]**数据边界**：背包槽位权威在 [PlayerInventory]；存档持久化应对其状态序列化，本仓库仅作配置查询。
extends Node

const ITEM_DATA_SCRIPT: Script = preload("res://src/framework/items/item_data.gd")
const EQUIPMENT_DATA_SCRIPT: Script = preload("res://src/framework/items/equipment_data.gd")
const CONSUMABLE_DATA_SCRIPT: Script = preload("res://src/framework/items/consumable_data.gd")

const ITEM_RESOURCE_DIR: String = "res://resources/stats/items"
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
## [code]res://resources/stats/items[/code] 是否已成功打开（至少一次 [method reload] 成功进入扫描）。
var _items_catalog_accessible: bool = false


func _ready() -> void:
	reload()


## 物品配置目录是否可读；进入战斗前可调用 [method ensure_items_catalog_ready]。
func is_items_catalog_accessible() -> bool:
	return _items_catalog_accessible


## 若尚未成功加载过目录则再执行 [method reload]；用于 [PlayScene] 等与背包相关的入口校验。
func ensure_items_catalog_ready() -> bool:
	if _items_catalog_accessible:
		return true
	reload()
	return _items_catalog_accessible


## 散落参数；玩法侧请经 [GameplayFeel] 读取，勿在战斗逻辑中直接依赖本方法。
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
	_world_drop_scatter_attempts = _FALLBACK_DROP_SCATTER_ATTEMPTS
	_world_drop_radius_min = _FALLBACK_DROP_RADIUS_MIN
	_world_drop_radius_max = _FALLBACK_DROP_RADIUS_MAX
	_world_drop_clearance_radius = _FALLBACK_DROP_CLEARANCE_RADIUS
	_load_world_drop_config()
	var dir := DirAccess.open(ITEM_RESOURCE_DIR)
	_items_catalog_accessible = dir != null
	if dir == null:
		push_warning("[ItemRepository] 物品目录不存在: %s" % ITEM_RESOURCE_DIR)
		return
	_scan_dir_recursive(ITEM_RESOURCE_DIR)


func has_item(item_id: StringName) -> bool:
	return _item_cache.has(item_id)


func get_item_data(item_id: StringName) -> Resource:
	return _item_cache.get(item_id, null) as Resource


func get_equipment_data(item_id: StringName) -> Resource:
	return _equipment_cache.get(item_id, null) as Resource


func get_consumable_data(item_id: StringName) -> Resource:
	return _consumable_cache.get(item_id, null) as Resource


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
			_index_item_resource(full_path)
		entry_name = dir.get_next()
	dir.list_dir_end()


func _index_item_resource(path: String) -> void:
	var res := load(path) as Resource
	if res == null:
		return
	var script_res: Script = res.get_script() as Script
	if script_res == ITEM_DATA_SCRIPT:
		var iid: StringName = res.get("item_id") as StringName
		if iid == &"":
			push_warning("[ItemRepository] ItemData 缺少 item_id: %s" % path)
			return
		if _item_cache.has(iid):
			push_warning("[ItemRepository] 重复 item_id (ItemData): %s" % String(iid))
			return
		_item_cache[iid] = res
	elif script_res == EQUIPMENT_DATA_SCRIPT:
		var iid_eq: StringName = res.get("item_id") as StringName
		if iid_eq == &"":
			push_warning("[ItemRepository] EquipmentData 缺少 item_id: %s" % path)
			return
		if _equipment_cache.has(iid_eq):
			push_warning("[ItemRepository] 重复 item_id (EquipmentData): %s" % String(iid_eq))
			return
		_equipment_cache[iid_eq] = res
	elif script_res == CONSUMABLE_DATA_SCRIPT:
		var iid_c: StringName = res.get("item_id") as StringName
		if iid_c == &"":
			push_warning("[ItemRepository] ConsumableData 缺少 item_id: %s" % path)
			return
		if _consumable_cache.has(iid_c):
			push_warning("[ItemRepository] 重复 item_id (ConsumableData): %s" % String(iid_c))
			return
		_consumable_cache[iid_c] = res


func _load_world_drop_config() -> void:
	if not ResourceLoader.exists(WORLD_DROP_CONFIG_PATH):
		return
	var res: Resource = load(WORLD_DROP_CONFIG_PATH) as Resource
	if res == null or res.get_script() != _WORLD_DROP_SCRIPT:
		push_warning("[ItemRepository] 非 WorldDropConfig: %s" % WORLD_DROP_CONFIG_PATH)
		return
	var scatter_v: Variant = res.get("drop_scatter_attempts")
	match typeof(scatter_v):
		TYPE_INT:
			_world_drop_scatter_attempts = scatter_v as int
		TYPE_FLOAT:
			_world_drop_scatter_attempts = int(scatter_v as float)
		_:
			if typeof(scatter_v) != TYPE_NIL:
				push_warning("[ItemRepository] WorldDropConfig.drop_scatter_attempts 类型无效，保留默认 %d。" % _FALLBACK_DROP_SCATTER_ATTEMPTS)
	var rmin_v: Variant = res.get("drop_radius_min")
	if typeof(rmin_v) in [TYPE_FLOAT, TYPE_INT]:
		_world_drop_radius_min = float(rmin_v)
	elif typeof(rmin_v) != TYPE_NIL:
		push_warning("[ItemRepository] WorldDropConfig.drop_radius_min 类型无效，保留默认。")
	var rmax_v: Variant = res.get("drop_radius_max")
	if typeof(rmax_v) in [TYPE_FLOAT, TYPE_INT]:
		_world_drop_radius_max = float(rmax_v)
	elif typeof(rmax_v) != TYPE_NIL:
		push_warning("[ItemRepository] WorldDropConfig.drop_radius_max 类型无效，保留默认。")
	var clr_v: Variant = res.get("drop_clearance_radius")
	if typeof(clr_v) in [TYPE_FLOAT, TYPE_INT]:
		_world_drop_clearance_radius = float(clr_v)
	elif typeof(clr_v) != TYPE_NIL:
		push_warning("[ItemRepository] WorldDropConfig.drop_clearance_radius 类型无效，保留默认。")
