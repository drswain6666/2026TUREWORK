extends Node2D

func set_icon(texture: Texture2D) -> void:
	if has_node("Sprite2D"):
		$Sprite2D.texture = texture

func _ready() -> void:
	# 简单的淡出效果
	var tween = create_tween()
	scale = Vector2.ZERO
	modulate.a = 1.0
	
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.2, 1.2), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.4).set_delay(0.1)
	
	tween.set_parallel(false)
	tween.tween_callback(queue_free)
