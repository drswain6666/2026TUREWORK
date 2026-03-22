## 宝箱死亡特效：一次性播放并自销毁。
class_name ChestDeathVFX
extends Node2D

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _cleanup_timer: Timer = $CleanupTimer


func _ready() -> void:
	if _sprite and _sprite.has_signal("animation_finished") and not _sprite.animation_finished.is_connected(_on_animation_finished):
		_sprite.animation_finished.connect(_on_animation_finished)
	if _cleanup_timer and not _cleanup_timer.timeout.is_connected(_on_cleanup_timeout):
		_cleanup_timer.timeout.connect(_on_cleanup_timeout)


func restart() -> void:
	modulate = Color(1, 1, 1, 1)
	scale = Vector2.ONE
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("default"):
		_sprite.play("default")
	# 复用单一 Timer，避免重复 restart 叠加多个回收计时器。
	if _cleanup_timer:
		_cleanup_timer.stop()
		_cleanup_timer.start()


func _on_animation_finished() -> void:
	_queue_free_safe()


func _on_cleanup_timeout() -> void:
	_queue_free_safe()


func _queue_free_safe() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion():
		return
	if _cleanup_timer:
		_cleanup_timer.stop()
	queue_free()
