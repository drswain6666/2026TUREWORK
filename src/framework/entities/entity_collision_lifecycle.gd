## 实体碰撞生命周期辅助
##
## 将死亡时剥除物理层、复活时恢复 Area/Collision 的递归逻辑从 [Entity] 基类中抽出，
## [br]便于阅读与单测，[Entity] 仍负责调用时机（[method Entity.die] / [method Entity.revive]）。
class_name EntityCollisionLifecycle
extends RefCounted


## 死亡瞬间：清空实体刚体层掩码并递归禁用子树中的碰撞与 Area 交互。
static func disable_for_death(entity: CharacterBody2D) -> void:
	entity.collision_layer = 0
	entity.collision_mask = 0
	_disable_nodes_recursive(entity)


## 复活：递归恢复子树碰撞与 Area（具体策略依赖节点类型，与基类原实现一致）。
static func restore_after_revive(root: Node) -> void:
	_enable_nodes_recursive(root)


static func _disable_nodes_recursive(node: Node) -> void:
	if node is Area2D:
		node.set_deferred("monitorable", false)
		node.set_deferred("monitoring", false)
		if "input_pickable" in node:
			node.set_deferred("input_pickable", false)

	if node is CollisionShape2D or node is CollisionPolygon2D:
		node.set_deferred("disabled", true)

	for child: Node in node.get_children():
		_disable_nodes_recursive(child)


static func _enable_nodes_recursive(node: Node) -> void:
	if node is Area2D:
		if node is Hurtbox:
			node.set_deferred("monitoring", false)
			node.set_deferred("monitorable", true)
		elif node is SensorComponent:
			node.set_deferred("monitoring", true)
			node.set_deferred("monitorable", false)
		else:
			node.set_deferred("monitoring", true)
			node.set_deferred("monitorable", true)

		if "input_pickable" in node:
			node.set_deferred("input_pickable", true)

	if node is CollisionShape2D or node is CollisionPolygon2D:
		node.set_deferred("disabled", false)

	for child: Node in node.get_children():
		_enable_nodes_recursive(child)
