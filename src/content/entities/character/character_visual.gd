extends EntityVisual

## Character 表现中介 (Character Visual Bridge)
## 负责 Character 的动画、翻转、武器同步及特效

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon: Sprite2D = $Weapon
@onready var footstep_effect: FootstepEffect = $FootstepEffect

## 脚步特效计时器
var _footstep_timer: float = 0.0

## 初始化表现层：材质实例隔离 + 帧事件映射配置。
func _setup_visual() -> void:
	# 物理复制材质，防止共享
	if sprite.material:
		sprite.material = sprite.material.duplicate()
	
	# 设置帧事件映射
	# 比如：在 "attack" 动画的第 3 帧触发 "impact" 事件
	frame_event_map = {
		"attack": { 3: "impact" },
		"slash": { 1: "spawn_vfx" }
	}

## 每帧处理移动表现与脚步反馈。
func _process(delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	_handle_movement_visuals(delta)
	_handle_footstep_visuals(delta)

## 移动表现处理：动画切换、左右翻转、武器朝向同步。
func _handle_movement_visuals(_delta: float) -> void:
	var velocity: Vector2 = entity.velocity

	if not _is_high_priority_playing:
		# 1. 处理动画
		if velocity.length() > 0.1:
			sprite.play("run")
		else:
			sprite.play("idle")

		# 2. 处理翻转 (使用整体缩放，包含武器和特效)
		var facing_x: float = entity.facing_direction.x
		if abs(velocity.x) > 0.1:
			facing_x = velocity.x
		if abs(facing_x) > 0.1:
			scale.x = -1.0 if facing_x < 0.0 else 1.0

	# 确保非高优先级状态下武器可见（除非逻辑显式隐藏）
	if weapon and not weapon.visible:
		weapon.visible = true

	# 始终更新武器朝向（攻击/追击时朝向目标，不因高优先级动画而跳过）
	super.update_weapon_rotation()

## 视觉动画路由：支持状态名到基础动画名的兼容映射。
func _play_visual_animation(anim_name: String) -> void:
	if not sprite: return
	
	if sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)
	else:
		# MOBA 状态机映射回基础动画
		if anim_name == "move" or anim_name == "chase" or anim_name == "walk":
			if sprite.sprite_frames.has_animation("run"):
				sprite.play("run")
			elif sprite.sprite_frames.has_animation("walk"):
				sprite.play("walk")

## 脚步效果逻辑：按角色配置间隔触发特效。
func _handle_footstep_visuals(delta: float) -> void:
	if entity == null or not entity.has_method("is_moving_for_visual"):
		return
	if entity.is_moving_for_visual():
		_footstep_timer += delta
		var interval: float = 0.3 # 默认间隔
		if "character_stats" in entity and entity.character_stats:
			interval = entity.character_stats.footstep_interval
			
		if _footstep_timer >= interval:
			if "footstep_clip" in entity:
				AudioEventBus.emit_request_play_sfx_sound(entity.footstep_clip, global_position)
			if footstep_effect:
				footstep_effect.play()
			_footstep_timer = 0.0
	else:
		_footstep_timer = 0.0

## 受击反馈入口（当前复用基类实现）。
func _on_health_changed(_current: float, _max: float) -> void:
	# 显式重写以自定义角色受击逻辑（比如震动或特殊音效）
	super._on_health_changed(_current, _max)

## 动画结束回调（保留角色死亡后的定制扩展点）。
func _on_animated_sprite_2d_animation_finished() -> void:
	super._on_animated_sprite_2d_animation_finished()
		
	if sprite.animation == "die":
		# 可以在这里做一些死亡后的视觉清理
		pass
