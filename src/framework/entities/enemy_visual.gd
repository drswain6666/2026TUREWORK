extends EntityVisual

## 敌人表现中介 (Enemy Visual Bridge)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _process(_delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	_handle_movement_visuals()

func _handle_movement_visuals() -> void:
	if _is_high_priority_playing:
		return
		
	if entity.velocity.length() > 0.1:
		sprite.play("walk") 
	else:
		sprite.play("idle")
	
	var flip_target = entity.facing_direction.x
	if abs(entity.velocity.x) > 0.1:
		flip_target = entity.velocity.x

	if abs(flip_target) > 0.1:
		scale.x = -1.0 if flip_target < 0 else 1.0

## 覆盖基类方法：怪物被选中时使用红色描边
func set_highlight(active: bool) -> void:
	if sprite and sprite.material:
		if active:
			# 设置为红色描边 (R=1.0, G=0.0, B=0.0)
			sprite.material.set_shader_parameter("outline_color", Color(1.0, 0.0, 0.0, 1.0))
		sprite.material.set_shader_parameter("is_highlighted", active)

func _play_visual_animation(anim_name: String) -> void:
	if not sprite: return
	
	if sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)
	else:
		# MOBA 状态机映射回基础动画
		if anim_name == "move" or anim_name == "chase" or anim_name == "run":
			if sprite.sprite_frames.has_animation("walk"):
				sprite.play("walk")
			elif sprite.sprite_frames.has_animation("run"):
				sprite.play("run")
