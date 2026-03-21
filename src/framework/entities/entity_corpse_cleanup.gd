## 尸体延时淡出并 [method Node.queue_free]（不占用 [Entity] 上的协程栈）。
extends RefCounted
class_name EntityCorpseCleanup


static func schedule(target: Entity) -> void:
	var tree: SceneTree = target.get_tree()
	if tree == null:
		target.queue_free()
		return

	var delay: float = Entity.CORPSE_CLEANUP_DELAY
	var fade: float = Entity.CORPSE_FADE_DURATION
	var timer: SceneTreeTimer = tree.create_timer(delay)
	timer.timeout.connect(
		func () -> void:
			if not is_instance_valid(target):
				return
			var tween: Tween = target.create_tween()
			tween.tween_property(target, "modulate:a", 0.0, fade)
			tween.tween_callback(target.queue_free)
	)
