## 盖伦表现层 (Garen Visual)
##
## 盖伦专属的表现中介，继承自 [EntityVisual]。
## [br]负责动画播放、翻转同步、武器显示及脚步特效。
extends EntityVisual

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon: Sprite2D = $Weapon
@onready var footstep_effect: FootstepEffect = $FootstepEffect

var _footstep_timer: float = 0.0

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

func _process(delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	_handle_movement_visuals(delta)
	_handle_footstep_visuals(delta)

func _handle_movement_visuals(_delta: float) -> void:
	if _is_high_priority_playing:
		return
		
	var vel = entity.velocity
	
	# 1. 处理动画
	if vel.length() > 0.1:
		sprite.play("run")
	else:
		sprite.play("idle")
	
	# 确保非高优先级状态下武器可见（除非逻辑显式隐藏）
	if weapon and not weapon.visible:
		weapon.visible = true
	
	# 2. 处理翻转 (使用整体缩放，包含武器和特效)
	var flip_target = entity.facing_direction.x
	if abs(vel.x) > 0.1:
		flip_target = vel.x
		
	if abs(flip_target) > 0.1:
		var side = flip_target < 0
		# 核心优化：直接缩放整个 Visual 节点
		# 这样子节点（AnimatedSprite2D, Weapon, FootstepEffect）会自动同步镜像
		scale.x = -1.0 if side else 1.0

	super.update_weapon_rotation()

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

func _handle_footstep_visuals(delta: float) -> void:
	if not "is_moving" in entity: return
	
	if entity.is_moving:
		_footstep_timer += delta
		var interval = 0.3 # 默认间隔
		if "garen_stats" in entity and entity.garen_stats:
			interval = entity.garen_stats.footstep_interval
			
		if _footstep_timer >= interval:
			if "footstep_clip" in entity:
				# AudioController.play(entity.footstep_clip, global_position)
				pass
			if footstep_effect:
				footstep_effect.play()
			_footstep_timer = 0.0
	else:
		_footstep_timer = 0.0

func _on_health_changed(_current: float, _max: float) -> void:
	# 显式重写以自定义角色受击逻辑（比如震动或特殊音效）
	super._on_health_changed(_current, _max)

# override base for specific death logic
func _on_animated_sprite_2d_animation_finished() -> void:
	super._on_animated_sprite_2d_animation_finished()
		
	if sprite.animation == "die":
		# 可以在这里做一些死亡后的视觉清理
		pass
