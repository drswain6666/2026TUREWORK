extends EntityVisual

## 敌人表现中介 (Enemy Visual Bridge)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

## 驱动怪物基础行走/待机表现。
func _process(_delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	_handle_movement_visuals()

## 根据速度与朝向刷新动画和左右翻转。
func _handle_movement_visuals() -> void:
	if _is_high_priority_playing:
		return
		
	if entity.velocity.length() > 0.1:
		sprite.play("walk") 
	else:
		sprite.play("idle")
	
	var facing_x: float = entity.facing_direction.x
	if abs(entity.velocity.x) > 0.1:
		facing_x = entity.velocity.x

	if abs(facing_x) > 0.1:
		scale.x = -1.0 if facing_x < 0.0 else 1.0

## 覆盖基类方法：怪物被选中时使用红色描边
func set_highlight(active: bool) -> void:
	if sprite and sprite.material:
		if active:
			# 设置为红色描边 (R=1.0, G=0.0, B=0.0)
			sprite.material.set_shader_parameter("outline_color", Color(1.0, 0.0, 0.0, 1.0))
		sprite.material.set_shader_parameter("is_highlighted", active)

## 视觉动画映射：状态机名 -> 怪物动画名。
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
