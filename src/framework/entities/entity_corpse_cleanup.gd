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
	var wr: WeakRef = weakref(target)
	var timer: SceneTreeTimer = tree.create_timer(delay)
	# 勿直接捕获 Entity：延时后可能已释放，会触发 “Lambda capture was freed”
	timer.timeout.connect(func() -> void:
		var ent: Variant = wr.get_ref()
		if not ent is Entity or not is_instance_valid(ent):
			return
		var e: Entity = ent as Entity
		var tween: Tween = e.create_tween()
		tween.tween_property(e, "modulate:a", 0.0, fade)
		tween.tween_callback(e.queue_free)
	, CONNECT_ONE_SHOT)
