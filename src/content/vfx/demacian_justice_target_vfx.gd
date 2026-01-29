## 盖伦 R 德玛西亚正义 目标身上特效
## 在目标身上播放一次后自动销毁。
## [br]缩放：在 Inspector 调 [member effect_scale]。
class_name DemacianJusticeTargetVFX
extends Node2D

## 特效显示缩放（在场景/实例上配置大小）
@export var effect_scale: Vector2 = Vector2(1.0, 1.0)

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	if _sprite:
		_sprite.scale = effect_scale
		if not _sprite.animation_finished.is_connected(_on_animation_finished):
			_sprite.animation_finished.connect(_on_animation_finished)


func _on_animation_finished() -> void:
	queue_free()
