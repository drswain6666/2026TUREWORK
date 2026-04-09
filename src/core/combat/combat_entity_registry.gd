class_name CombatEntityRegistry
extends RefCounted

static var _entities: Dictionary = {}


static func register_entity(entity: Node) -> void:
	if entity == null:
		return
	_entities[entity.get_instance_id()] = weakref(entity)


static func unregister_entity(entity: Node) -> void:
	if entity == null:
		return
	_entities.erase(entity.get_instance_id())


static func get_entity(instance_id: int) -> Node:
	if instance_id == 0:
		return null
	if not _entities.has(instance_id):
		return null
	var r: WeakRef = _entities[instance_id] as WeakRef
	if r == null:
		_entities.erase(instance_id)
		return null
	var n: Node = r.get_ref() as Node
	if n == null or not is_instance_valid(n):
		_entities.erase(instance_id)
		return null
	return n
