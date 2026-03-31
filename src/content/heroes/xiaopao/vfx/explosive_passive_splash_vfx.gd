extends Node2D
## 播放子节点 [AnimatedSprite2D] 的 default 动画一次后 [method Node.queue_free]。

func _ready() -> void:
	var spr: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if spr == null or spr.sprite_frames == null:
		queue_free()
		return
	if not spr.sprite_frames.has_animation(&"default"):
		queue_free()
		return
	spr.animation_finished.connect(_on_animation_finished, CONNECT_ONE_SHOT)
	spr.play(&"default")


func _on_animation_finished() -> void:
	queue_free()
