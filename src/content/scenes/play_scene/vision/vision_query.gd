class_name VisionQuery
extends RefCounted


static func get_vision_system(from_node: Node) -> Node:
	if from_node == null:
		return null
	var tree: SceneTree = from_node.get_tree()
	if tree == null:
		return null
	var scene: Node = tree.current_scene
	if scene == null:
		return null
	if not scene.has_method("get_vision_system"):
		return null
	return scene.call("get_vision_system") as Node


static func is_entity_visible_for_player(from_node: Node, target: Node) -> bool:
	if target == null:
		return false
	var vision_system: Node = get_vision_system(from_node)
	if vision_system == null:
		return true
	if not vision_system.has_method("is_entity_visible"):
		return true
	return bool(vision_system.call("is_entity_visible", target))

