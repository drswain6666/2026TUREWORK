## 小炮表现层 (Xiaopao Visual)
##
## 由薇恩模板复制的表现中介，继承自 [EntityVisual]。
## [br]负责动画播放、翻转同步、武器显示及脚步特效。
extends EntityVisual

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon: Sprite2D = $Weapon
@onready var footstep_effect: FootstepEffect = $FootstepEffect

## 脚步特效计时器
var _footstep_timer: float = 0.0

## 初始化表现层资源与帧事件映射。
func _setup_visual() -> void:
	# 物理复制材质，防止共享
	if sprite.material:
		sprite.material = sprite.material.duplicate()
	
	# 设置帧事件映射
	frame_event_map = {
		"attack": { 3: "impact" }
	}

## 每帧驱动移动表现与脚步反馈。
func _process(delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	_handle_movement_visuals(delta)
	_handle_footstep_visuals(delta)

## 处理移动动画、翻转和武器朝向。
func _handle_movement_visuals(_delta: float) -> void:
	var velocity: Vector2 = entity.velocity

	if not _is_high_priority_playing:
		# 1. 处理动画
		if velocity.length() > 0.1:
			sprite.play("run")
		else:
			sprite.play("idle")

	# 2. 处理翻转 (使用整体缩放，包含武器和特效)
	# 攻击/追击时用目标方向翻转，避免武器朝敌人但角色背对
	var facing_x: float = entity.facing_direction.x
	var command_receiver: CommandReceiverComponent = entity.get_component(CommandReceiverComponent)
	var state_machine: FiniteStateMachine = entity.get_component(FiniteStateMachine)
	var state_name: String = ""
	if state_machine and state_machine.current_state:
		state_name = str(state_machine.current_state.name).to_lower()
	if command_receiver and (state_name == "attack" or state_name == "chase"):
		var target: Node = command_receiver.get_target_entity()
		if target and is_instance_valid(target):
			var from_pos: Vector2 = Vector2.ZERO
			if entity.has_method("get_physics_position"):
				from_pos = entity.get_physics_position()
			elif entity is Node2D:
				from_pos = (entity as Node2D).global_position
			var to_pos: Vector2 = Vector2.ZERO
			if target.has_method("get_physics_position"):
				to_pos = target.get_physics_position()
			elif target is Node2D:
				to_pos = (target as Node2D).global_position
			var direction: Vector2 = (to_pos - from_pos).normalized()
			if direction.length() > 0.01:
				facing_x = direction.x
	if abs(velocity.x) > 0.1:
		facing_x = velocity.x
	if abs(facing_x) > 0.1:
		scale.x = -1.0 if facing_x < 0.0 else 1.0

	# 确保非高优先级状态下武器可见（除非逻辑显式隐藏）
	if weapon and not weapon.visible:
		weapon.visible = true

	# 始终更新武器朝向（攻击/追击时朝向目标，不因高优先级动画而跳过）
	super.update_weapon_rotation()

## 视觉动画映射：状态机动画名兼容到角色资源动画名。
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

## 按移动状态与配置间隔触发脚步特效。
func _handle_footstep_visuals(delta: float) -> void:
	if entity == null or not entity.has_method("is_moving_for_visual"):
		return
	if entity.is_moving_for_visual():
		_footstep_timer += delta
		var interval: float = 0.3 # 默认间隔
		if "xiaopao_stats" in entity and entity.xiaopao_stats:
			interval = entity.xiaopao_stats.footstep_interval
			
		if _footstep_timer >= interval:
			if "footstep_clip" in entity:
				AudioController.play(entity.footstep_clip, global_position)
			if footstep_effect:
				footstep_effect.play()
			_footstep_timer = 0.0
	else:
		_footstep_timer = 0.0

## 受击反馈入口（当前沿用基类实现）。
func _on_health_changed(_current: float, _max: float) -> void:
	# 显式重写以自定义角色受击逻辑（比如震动或特殊音效）
	super._on_health_changed(_current, _max)

## 动画结束回调：保留死亡收尾的定制扩展点。
func _on_animated_sprite_2d_animation_finished() -> void:
	super._on_animated_sprite_2d_animation_finished()
		
	if sprite.animation == "die":
		# 可以在这里做一些死亡后的视觉清理
		pass
