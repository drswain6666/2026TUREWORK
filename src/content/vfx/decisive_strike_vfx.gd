## 盖伦 Q 特效 (Decisive Strike VFX)
## 使用序列帧播放一次后自动销毁。
class_name DecisiveStrikeVFX
extends AbilityManifest

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	if _sprite and not _sprite.animation_finished.is_connected(_on_animation_finished):
		_sprite.animation_finished.connect(_on_animation_finished)


func _on_animation_finished() -> void:
	queue_free()

