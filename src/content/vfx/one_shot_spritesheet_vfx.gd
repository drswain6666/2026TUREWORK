## 序列帧播一次后自销毁（用于命中点等世界坐标特效）。
class_name OneShotSpritesheetVfx
extends Node2D

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	if _sprite and _sprite.has_signal("animation_finished") and not _sprite.animation_finished.is_connected(_on_animation_finished):
		_sprite.animation_finished.connect(_on_animation_finished)


func restart() -> void:
	modulate = Color(1, 1, 1, 1)
	scale = Vector2.ONE
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("default"):
		_sprite.play("default")


func _on_animation_finished() -> void:
	if is_instance_valid(self) and not is_queued_for_deletion():
		queue_free()
