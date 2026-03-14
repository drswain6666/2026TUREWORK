## 点击反馈特效
##
## 提供一个短时“缩小+淡出”反馈，播放完成后自动销毁。
extends Node2D

## 设置图标纹理（存在 Sprite2D 子节点时生效）。
func set_icon(texture: Texture2D) -> void:
	if has_node("Sprite2D"):
		$Sprite2D.texture = texture

## 启动反馈动画并在结束后释放节点。
func _ready() -> void:
	# 初始状态：正常大小 (1.0)
	modulate.a = 1.0
	
	var tween = create_tween()
	
	# 并行处理缩放和透明度，模拟“极速缩小 -> 消失”
	tween.set_parallel(true)
	
	# 1. 极速缩小到 0。使用 TRANS_QUART 和 EASE_IN 产生向中心坍缩的加速度感
	tween.tween_property(self, "scale", Vector2.ZERO, 0.15)\
		.set_trans(Tween.TRANS_QUART)\
		.set_ease(Tween.EASE_IN)
	
	# 2. 透明度同步消失
	tween.tween_property(self, "modulate:a", 0.0, 0.15)\
		.set_trans(Tween.TRANS_EXPO)\
		.set_ease(Tween.EASE_IN)
	
	# 3. 播放完成后销毁节点
	tween.set_parallel(false)
	tween.tween_callback(queue_free)
