## 死亡触发器：实体 [signal Entity.died] 时实例化表现场景（如自爆范围伤害）。
## [br]不占用技能槽，避免与 [AbilityController.on_owner_died] 生命周期冲突。
class_name OnDeathTriggerComponent
extends Node

@export var death_manifest_scene: PackedScene
## 使用 [method Entity.get_physics_position] 作为爆炸中心（否则用 [member Node2D.global_position]）
@export var use_physics_position: bool = true


func _ready() -> void:
	var ent: Node = NodeUtils.get_first_parent_of_type(self, Entity)
	if ent == null:
		push_warning("[OnDeathTriggerComponent] 需挂在 Entity 子树下")
		return
	if not ent.has_signal("died"):
		return
	if not ent.died.is_connected(_on_owner_died):
		ent.died.connect(_on_owner_died)


func _on_owner_died(_dead: Node) -> void:
	if death_manifest_scene == null:
		return
	var ent: Entity = NodeUtils.get_first_parent_of_type(self, Entity) as Entity
	var origin: Vector2 = ent.global_position if ent else get_parent().global_position
	if ent and use_physics_position:
		origin = ent.get_physics_position()
	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root
	var inst: Node = death_manifest_scene.instantiate()
	root.add_child(inst)
	if inst is Node2D:
		(inst as Node2D).global_position = origin
	if inst.has_method(&"configure_death_explosion"):
		inst.call(&"configure_death_explosion", origin, ent)
