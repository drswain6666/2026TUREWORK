## 玩家死亡喷血：由死亡流程统一回收，序列帧播完后保留最后一帧，粒子按自身渐隐结束。
class_name PlayerDeathBloodVfx
extends Node2D

@onready var _particles: CPUParticles2D = $BloodParticles
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	modulate = Color.WHITE
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("default"):
		if not _sprite.animation_finished.is_connected(_on_sprite_animation_finished):
			_sprite.animation_finished.connect(_on_sprite_animation_finished)


## [param hit_direction] 与受击粒子一致：来自 [DamageData.direction]（自攻击源指向受击者），为零则沿用场景默认。
func play_once(hit_direction: Vector2 = Vector2.ZERO) -> void:
	if _particles:
		if hit_direction.length() > 0.1:
			_particles.direction = hit_direction.normalized()
		_particles.restart()
		_particles.emitting = true
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("default"):
		_sprite.visible = true
		_sprite.frame = 0
		_sprite.play("default")


func _on_sprite_animation_finished() -> void:
	if _sprite == null:
		return
	var frame_count: int = _sprite.sprite_frames.get_frame_count("default")
	if frame_count > 0:
		_sprite.frame = frame_count - 1
	_sprite.visible = true
	# 用 pause 停在当前帧；stop 会重置到首帧。
	_sprite.pause()
