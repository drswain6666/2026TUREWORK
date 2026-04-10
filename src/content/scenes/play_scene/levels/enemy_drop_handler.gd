## 监听关卡内敌人死亡，按表解析掉落并在世界生成掉落物
class_name EnemyDropHandler
extends Node

const _DROP_PKG_SCRIPT: Script = preload("res://src/framework/items/drop_package_data.gd")

var _play_scene: Node = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func bind(scene: Node, _level_manager: Node) -> void:
	_play_scene = scene
	if is_instance_valid(LevelEventBus):
		if not LevelEventBus.level_enemy_died.is_connected(_on_level_enemy_died):
			LevelEventBus.level_enemy_died.connect(_on_level_enemy_died)
	else:
		push_warning("[EnemyDropHandler] LevelEventBus unavailable")


func _on_level_enemy_died(_level_manager_id: int, enemy_node_id: int) -> void:
	var obj: Object = instance_from_id(enemy_node_id)
	if obj == null or not is_instance_valid(obj):
		return
	_on_enemy_defeated(obj as Node)


func _on_enemy_defeated(entity: Node) -> void:
	if not is_instance_valid(entity) or not (entity is Enemy):
		return
	if not is_instance_valid(ItemRepository):
		return
	var enemy: Enemy = entity as Enemy
	var es: EnemyStats = enemy.enemy_stats
	if es == null:
		return
	var mid: int = es.monster_id
	if mid <= 0:
		return
	var pkg_ids: PackedInt32Array = PackedInt32Array()
	if is_instance_valid(EnemyRepository) and EnemyRepository.has_method("get_drop_package_ids"):
		pkg_ids = EnemyRepository.get_drop_package_ids(mid)
	if pkg_ids.is_empty():
		return
	var origin: Vector2 = enemy.get_physics_position()
	var world_items: PlaySceneWorldItems = null
	if _play_scene and _play_scene.has_method("get_world_items"):
		world_items = _play_scene.get_world_items() as PlaySceneWorldItems
	if world_items == null:
		return
	var batch: Array = []
	for i: int in range(pkg_ids.size()):
		var pid: int = int(pkg_ids[i])
		var pkg_res: Resource = ItemRepository.get_drop_package_data(pid)
		if pkg_res == null or pkg_res.get_script() != _DROP_PKG_SCRIPT:
			continue
		var drops: Variant = DropResolver.resolve_package(pkg_res as DropPackageData, _rng)
		if not drops is Array:
			continue
		for d: Variant in drops:
			if not d is Dictionary:
				continue
			var dd: Dictionary = d as Dictionary
			var iid: StringName = dd.get("item_id", &"") as StringName
			var ct: int = int(dd.get("count", 1))
			if iid.is_empty() or ct <= 0:
				continue
			for _u: int in range(ct):
				batch.append({"item_id": iid})
	if not batch.is_empty():
		world_items.spawn_enemy_drops_batch(origin, batch)
