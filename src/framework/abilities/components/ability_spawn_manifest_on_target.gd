## 在目标身上生成表现层 (Ability Spawn Manifest On Target)
##
## 在技能目标（context.targets[0]）身上或位置生成表现层场景。
## [br]用于盖伦 R 等在怪物/目标身上显示的特效。
class_name AbilitySpawnManifestOnTarget
extends AbilityComponent

## 要生成的表现层场景（Node2D，无需继承 AbilityManifest）。
@export var manifest_scene: PackedScene

## 是否作为目标的子节点（true 则跟随目标移动）。
@export var set_as_child: bool = true

## 相对目标的偏移。
@export var spawn_offset: Vector2 = Vector2.ZERO


func _activate(context: AbilityContext) -> void:
	if not manifest_scene:
		push_warning("[AbilitySpawnManifestOnTarget] manifest_scene 未配置")
		return
	if context.targets.is_empty():
		return

	var target = context.targets[0]
	if not target is Node2D:
		return

	var target_node: Node2D = target as Node2D
	var inst: Node2D = manifest_scene.instantiate() as Node2D
	if not inst:
		return

	if set_as_child:
		target_node.add_child(inst)
		inst.position = spawn_offset
	else:
		var root := get_tree().get_root()
		root.add_child(inst)
		inst.global_position = target_node.global_position + spawn_offset
