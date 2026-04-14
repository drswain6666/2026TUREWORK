## 表现中介基类 (Visual Bridge Base)
## 负责监听 Entity 的状态变化并驱动视觉效果（动画、粒子、声音等），实现逻辑与表现的分离。
class_name EntityVisual
extends Node2D

const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")
const _DefaultEntityShader = preload("res://src/framework/shaders/entity.gdshader")
const _RecolorEntityShader = preload("res://src/framework/shaders/entity_recolor.gdshader")

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
@onready var weapon_animation: AnimationPlayer = get_node_or_null("WeaponAnimation")

## 是否正在播放高优先级动画（如受击/死亡）
var _is_high_priority_playing: bool = false

@export_group("武器表现")
## 备注：武器贴图中「尖端 / 瞄准方向」相对 [Weapon] 节点局部 +X 轴的逆时针偏角（度）。
## 横版贴图（头朝右、与 +X 一致）填 0；斜向美术（头朝右下，常见约 +45°）填 45。
@export var 武器朝向偏移角度_度: float = 45.0
@export_storage var weapon_forward_offset_degrees: float:
	get:
		return 武器朝向偏移角度_度
	set(value):
		武器朝向偏移角度_度 = value

## 武器在场景中的初始旋转（非攻击状态下保持此角度）
var _weapon_default_rotation: float = 0.0

## 备注：换弹期间每帧叠加的转角（弧度/秒），表现为快速转枪；换弹一结束即清零，避免拖尾。
@export var 换弹转枪角速度_弧度每秒: float = 30.0
@export_storage var reload_weapon_spin_radians_per_second: float:
	get:
		return 换弹转枪角速度_弧度每秒
	set(value):
		换弹转枪角速度_弧度每秒 = value
var _reload_spin_extra: float = 0.0

## 本段攻击使用的朝向角（触发攻击时算一次，离开 attack 时清空，避免每帧重算）
var _attack_weapon_base_angle: float = NAN

## 普攻结束瞬间的武器转角快照（不含换弹叠加角），用于「保持瞄准」窗口内冻结朝向。
var _weapon_aim_hold_rotation_snapshot: float = 0.0
## 保持瞄准的截止时间（毫秒时间戳）；0 表示未启用。
var _weapon_aim_hold_until_msec: int = 0
## 离开 [code]attack[/code] 后，在若干秒内保持最后一次瞄准角，再交给 chase 每帧跟目标。
## [br]为 0 时行为与原先一致。远程高攻速可略调大，减轻 attack↔chase 切换时枪身来回甩动。
@export_range(0.0, 2.0, 0.01, "or_greater") var 普攻后武器瞄准保持秒: float = 0.0
@export_storage var weapon_aim_hold_after_attack_sec: float:
	get:
		return 普攻后武器瞄准保持秒
	set(value):
		普攻后武器瞄准保持秒 = value

## 帧事件映射表 (Frame-Event Mapping)
## 格式: { "动画名": { 帧序号: "事件名" } }
## 例如: { "slash": { 3: "impact" } }
var frame_event_map: Dictionary = {}
const _DEFAULT_HURT_SOUND: AudioConfig = preload("res://resources/audio/configs/entity_hurt_common.tres")

@export_group("受击反馈")
## 玩家请在「玩家受击反馈配置 → 音效」中配置受击音；默认档案已含工程通用音。
## 此项仅用于敌人（或非 character）、或玩家未挂档案时的回退；留空则用工程默认 [code]entity_hurt_common[/code]。
@export var 敌人受击音效: AudioConfig
## 备注：玩家专属反馈模板（白闪次数/受击音/震屏倍率）。
@export var 玩家受击反馈配置: CharacterHitFeedbackProfile
@export_storage var character_hit_feedback_profile: CharacterHitFeedbackProfile:
	get:
		return 玩家受击反馈配置
	set(value):
		玩家受击反馈配置 = value
## 备注：命中档位（轻/中/重）映射到通用抖动与闪白时长的配置。
@export var 命中档位视觉配置: Resource = preload("res://resources/system/hit_feedback/entity_hit_reaction_default.tres")
@export_storage var hit_reaction_visual_profile: Resource:
	get:
		return 命中档位视觉配置
	set(value):
		命中档位视觉配置 = value

## 受击抖动应回到的本地坐标（场景里 Visual 相对父节点的默认位移）。多段 tween 重叠时若每次以「当前 position」为原点回弹，会累计偏移，导致贴图与影子、技能特效错位。
var _hurt_shake_rest_position: Vector2 = Vector2.ZERO
var _hurt_shake_tween: Tween = null
var _character_hit_flash_tween: Tween = null
var _hurt_flash_default_color: Color = Color.WHITE
var _death_tint_active: bool = false
var _death_sequence_animation_locked: bool = false
var _sprite_modulate_before_death_tint: Color = Color.WHITE
var _weapon_modulate_before_death_tint: Color = Color.WHITE
var _weapon_visible_before_death_tint: bool = true

const _DEATH_TINT_COLOR: Color = Color(1.0, 0.25, 0.25, 1.0)


func _ready() -> void:
	if not entity:
		push_error("EntityVisual 必须作为 Entity 的子节点！")
		return
	
	# 连接基础信号
	if not entity.health_changed.is_connected(_on_health_changed):
		entity.health_changed.connect(_on_health_changed)
	if not entity.damaged.is_connected(_on_damaged):
		entity.damaged.connect(_on_damaged)
	if not entity.died.is_connected(_on_died):
		entity.died.connect(_on_died)
	if not entity.animation_requested.is_connected(_on_animation_requested):
		entity.animation_requested.connect(_on_animation_requested)
	if not entity.fsm_state_changed.is_connected(_on_fsm_state_changed):
		entity.fsm_state_changed.connect(_on_fsm_state_changed)
	
	# 连接序列帧变化信号，用于同步逻辑事件
	var sprite = get_sprite_node()
	if sprite:
		if not sprite.frame_changed.is_connected(_on_sprite_frame_changed):
			sprite.frame_changed.connect(_on_sprite_frame_changed)
		if sprite.has_signal("animation_finished"):
			if not sprite.animation_finished.is_connected(_on_animated_sprite_2d_animation_finished):
				sprite.animation_finished.connect(_on_animated_sprite_2d_animation_finished)
	
	if weapon_animation:
		if not weapon_animation.animation_finished.is_connected(_on_weapon_animation_finished):
			weapon_animation.animation_finished.connect(_on_weapon_animation_finished)
	
	_setup_visual()
	var weapon_node = get_weapon_node()
	if weapon_node:
		_weapon_default_rotation = weapon_node.rotation
	## 子节点 [code]Visual._ready[/code] 先于父 [code]Entity._ready[/code]；弹药组件在 [code]EntityComponentRuntime.setup_components[/code] 里添加，须延后启用 [code]_physics_process[/code] 以驱动换弹转枪角。
	call_deferred("_deferred_enable_ammo_reload_physics")
	_hurt_shake_rest_position = position
	var hurt_sprite: AnimatedSprite2D = get_sprite_node()
	if hurt_sprite and hurt_sprite.material:
		var hurt_color_value: Variant = hurt_sprite.material.get_shader_parameter("hurt_color")
		if hurt_color_value is Color:
			_hurt_flash_default_color = hurt_color_value


func _deferred_enable_ammo_reload_physics() -> void:
	if not is_inside_tree() or entity == null or not entity.has_method("get_component"):
		return
	if entity.get_component(_AmmoReloadScr) == null:
		return
	set_physics_process(true)


func _exit_tree() -> void:
	if _hurt_shake_tween != null and is_instance_valid(_hurt_shake_tween):
		_hurt_shake_tween.kill()
		_hurt_shake_tween = null
	if _character_hit_flash_tween != null and is_instance_valid(_character_hit_flash_tween):
		_character_hit_flash_tween.kill()
		_character_hit_flash_tween = null
	_set_hurt_shader_enabled(false)
	_set_hurt_shader_color(_hurt_flash_default_color)
	position = _hurt_shake_rest_position
	_disconnect_entity_signals()
	_disconnect_visual_node_signals()


## 设置高光显示
func set_highlight(active: bool) -> void:
	var sprite: AnimatedSprite2D = get_sprite_node()
	if not sprite or not sprite.material:
		return
	sprite.material.set_shader_parameter("is_highlighted", active)

func _on_sprite_frame_changed() -> void:
	var sprite: AnimatedSprite2D = get_sprite_node()
	if not sprite:
		return
	
	var anim_name: StringName = sprite.animation
	var frame_index: int = sprite.frame
	
	if frame_event_map.has(anim_name):
		var events: Dictionary = frame_event_map[anim_name]
		if events.has(frame_index):
			trigger_visual_event(events[frame_index])

func _setup_visual() -> void:
	# 关键修复：物理复制材质，防止所有实例共享同一个 ShaderMaterial 导致“一被打全闪红”
	var sprite: AnimatedSprite2D = get_sprite_node()
	if not sprite:
		return
	if sprite.material:
		sprite.material = sprite.material.duplicate()
	else:
		var default_material := ShaderMaterial.new()
		default_material.shader = _DefaultEntityShader
		sprite.material = default_material
		## 无场景材质时由脚本建默认材质：沿用原先 Visual 导出默认（约 1px 黑描边）。有场景 SubResource 时描边在材质里调即可。
		sprite.material.set_shader_parameter("base_outline_width", 1.0)
		sprite.material.set_shader_parameter("base_outline_color", Color.BLACK)
	## 敌人黑描边须在父节点 [code]Enemy._ready[/code] 的 [code]add_to_group("enemy")[/code] 之后处理：子节点 [code]Visual._ready[/code] 更早执行，同帧内 [code]is_in_group("enemy")[/code] 仍为 false。
	var mat_shader: Shader = sprite.material.shader
	if mat_shader == _DefaultEntityShader or mat_shader == _RecolorEntityShader:
		call_deferred("_deferred_apply_enemy_entity_outline_if_needed")

func _deferred_apply_enemy_entity_outline_if_needed() -> void:
	if not is_inside_tree() or entity == null or not entity.is_in_group("enemy"):
		return
	var sprite_deferred: AnimatedSprite2D = get_sprite_node()
	if sprite_deferred == null or sprite_deferred.material == null:
		return
	var sh: Shader = sprite_deferred.material.shader
	if sh != _DefaultEntityShader and sh != _RecolorEntityShader:
		return
	sprite_deferred.material.set_shader_parameter("base_outline_width", 1.0)
	sprite_deferred.material.set_shader_parameter("base_outline_color", Color.BLACK)

func _on_animation_requested(anim_name: String, is_high_priority: bool) -> void:
	if _is_high_priority_playing and not is_high_priority:
		return
	
	_is_high_priority_playing = is_high_priority
	_play_visual_animation(anim_name)

func _on_fsm_state_changed(new_state: String, old_state: String) -> void:
	if _death_sequence_animation_locked:
		return
	## 必须在高优先级早退之前执行：否则受击等片段期间离开 attack 时无法启动「射后保持」。
	try_arm_weapon_post_attack_hold(old_state, new_state)
	if _is_high_priority_playing:
		return
		
	# 默认行为：尝试直接播放同名动画
	# 例如 State 叫 "idle"，就播放 "idle" 动画
	_play_visual_animation(new_state)
	
	# 如果回到基础状态，尝试重置武器动画
	if weapon_animation and weapon_animation.has_animation("RESET"):
		weapon_animation.play("RESET")


## 由 FSM 信号驱动（不依赖 [method update_weapon_rotation] 每帧更新上一状态），避免 physics/process 顺序导致从未记下 attack。
func try_arm_weapon_post_attack_hold(old_state: String, new_state: String) -> void:
	var old_key: String = old_state.to_lower()
	var new_key: String = new_state.to_lower()
	if old_key != "attack" or new_key == "attack":
		return
	if weapon_aim_hold_after_attack_sec <= 0.0:
		return
	var w: Node2D = get_weapon_node()
	if w == null:
		return
	var now_msec: int = Time.get_ticks_msec()
	_weapon_aim_hold_until_msec = now_msec + int(round(weapon_aim_hold_after_attack_sec * 1000.0))
	_weapon_aim_hold_rotation_snapshot = w.rotation - _reload_spin_extra

func _play_visual_animation(_anim_name: String) -> void:
	# 子类实现具体播放逻辑 (Sprite or AnimationPlayer)
	pass

## 播放武器专门的动画（由 WeaponAnimation 提供）
func play_weapon_animation(anim_name: String) -> void:
	if weapon_animation and weapon_animation.has_animation(anim_name):
		weapon_animation.play(anim_name)

func _on_animated_sprite_2d_animation_finished() -> void:
	if _death_sequence_animation_locked:
		return
	_is_high_priority_playing = false
	if entity:
		entity.on_action_finished()

func _on_weapon_animation_finished(_anim_name: String) -> void:
	_is_high_priority_playing = false
	if entity:
		entity.on_action_finished()


func _physics_process(delta: float) -> void:
	if entity == null or entity.is_dead:
		_reload_spin_extra = 0.0
		return
	var ammo: Node = entity.get_component(_AmmoReloadScr)
	if ammo == null:
		_reload_spin_extra = 0.0
		return
	if ammo.is_reloading():
		_reload_spin_extra += delta * reload_weapon_spin_radians_per_second
	else:
		## 累加量可达数十弧度，若用 move_toward 向 0 衰减会拖很久，看起来像换弹结束后枪还在转。
		_reload_spin_extra = 0.0


## 供外部（如 AnimationPlayer 的方法轨道）调用，用于同步逻辑事件
func trigger_visual_event(event_name: String) -> void:
	if entity:
		entity.visual_event.emit(event_name)

func _on_health_changed(_current: float, _max: float) -> void:
	pass

func _on_hurt_shake_tween_finished(finished_tween: Tween) -> void:
	if _hurt_shake_tween == finished_tween:
		_hurt_shake_tween = null


func _fallback_hurt_sound() -> AudioConfig:
	return 敌人受击音效 if 敌人受击音效 != null else _DEFAULT_HURT_SOUND


func _on_damaged(amount: float, damage_data: DamageData = null) -> void:
	if _is_lethal_damage_event():
		# 致死一击：不播放普通 hit 反馈，但仍显示最终伤害飘字。
		_show_damage_float_text(amount, damage_data)
		return
	var use_character_feedback: bool = _should_apply_character_hit_feedback(damage_data)
	# 触发受击视觉反馈（闪白、抖动、定向粒子）
	_show_hurt_effect(damage_data, use_character_feedback)
	if use_character_feedback:
		_play_character_hit_feedback(damage_data)
	else:
		var fb: AudioConfig = _fallback_hurt_sound()
		if fb:
			AudioEventBus.emit_request_play_sfx_sound(fb, global_position)
	
	_show_damage_float_text(amount, damage_data)


func _show_damage_float_text(amount: float, damage_data: DamageData = null) -> void:
	# 纯击退/0 伤结算仍会走 damaged（僵直、击退、受击表现），但不弹伤害数字
	if amount <= 0.0:
		return
	var spawn_pos: Vector2 = global_position + Vector2(0, -20)
	if damage_data != null and damage_data.is_critical:
		FloatText.show_critical_damage_text(str(amount), spawn_pos, entity)
	else:
		FloatText.show_damage_text(str(amount), spawn_pos, null, entity)


func _is_lethal_damage_event() -> bool:
	if entity == null:
		return false
	if entity.is_dead:
		return true
	if not entity.has_method("get_component"):
		return false
	var hp_comp: HealthComponent = entity.get_component(HealthComponent) as HealthComponent
	if hp_comp == null:
		return false
	return hp_comp.current_health <= 0.0


func _on_died(_entity: Node) -> void:
	_on_animation_requested("die", true)

func _show_hurt_effect(damage_data: DamageData = null, suppress_flash: bool = false) -> void:
	# 获取打击配置（如果没有则使用默认值）
	var effect: HitEffectData = damage_data.hit_effect if damage_data and damage_data.hit_effect else null
	var reaction_tier: int = _resolve_effect_reaction_tier(effect)
	var shake_val: float = _get_reaction_shake_intensity(reaction_tier)
	var shake_dur: float = _get_reaction_shake_duration(reaction_tier)
	var flash_dur: float = _get_reaction_flash_duration(reaction_tier)

	# 1. Shader 闪白反馈（勿在 lambda 中捕获 sprite：对象释放后会出现 “Lambda capture was freed”）
	var sprite: AnimatedSprite2D = get_sprite_node()
	if not suppress_flash and sprite and sprite.material:
		_set_hurt_shader_color(_hurt_flash_default_color)
		_set_hurt_shader_enabled(true)
		get_tree().create_timer(flash_dur).timeout.connect(_end_hurt_flash_shader, CONNECT_ONE_SHOT)

	# 2. 快速抖动反馈 (Hit Shake)；带击退时不摇整棵 Visual，避免与位移叠加成「摇头」感（闪白/粒子仍保留）
	var skip_pos_shake: bool = damage_data != null and damage_data.knockback_force > 0.0
	if not skip_pos_shake:
		if _hurt_shake_tween != null and is_instance_valid(_hurt_shake_tween):
			_hurt_shake_tween.kill()
		position = _hurt_shake_rest_position
		var rest: Vector2 = _hurt_shake_rest_position
		var shake_offset: Vector2 = Vector2(randf_range(-shake_val, shake_val), randf_range(-shake_val * 0.5, shake_val * 0.5))
		_hurt_shake_tween = create_tween()
		_hurt_shake_tween.tween_property(self, "position", rest + shake_offset, shake_dur * 0.33)
		_hurt_shake_tween.tween_property(self, "position", rest - shake_offset * 0.5, shake_dur * 0.33)
		_hurt_shake_tween.tween_property(self, "position", rest, shake_dur * 0.33)
		var tw: Tween = _hurt_shake_tween
		_hurt_shake_tween.finished.connect(_on_hurt_shake_tween_finished.bind(tw), CONNECT_ONE_SHOT)

	# 3. 定向粒子噴出 (Directional Hit Particles)；DoT 等在 DamageData 上置 suppress_hit_particles 跳过
	var skip_hit_particles: bool = damage_data != null and damage_data.suppress_hit_particles
	if not skip_hit_particles:
		# 检查是否需要生成覆盖型的专用特效粒子
		if effect and effect.override_particles and effect.hit_particle_scene:
			var scene_instance: Node = effect.hit_particle_scene.instantiate()
			if scene_instance is Node2D:
				add_child(scene_instance)
				scene_instance.global_position = global_position
				if scene_instance.has_method("restart"): scene_instance.restart()
				# 自动清理：用 WeakRef 避免定时器 lambda 捕获已释放的 Node
				var particle_wr: WeakRef = weakref(scene_instance)
				get_tree().create_timer(2.0).timeout.connect(_queue_free_if_weakref_valid.bind(particle_wr), CONNECT_ONE_SHOT)
		else:
			# 播放通用受击粒子
			var particles: CPUParticles2D = NodeUtils.get_child_of_type(self, CPUParticles2D, true)
			if particles is CPUParticles2D:
				if damage_data and damage_data.direction.length() > 0.1:
					var hit_dir: Vector2 = damage_data.direction
					hit_dir.x *= sign(scale.x)
					particles.direction = hit_dir
				else:
					var backward: Vector2 = -entity.facing_direction if entity else Vector2.UP
					backward.x *= sign(scale.x)
					particles.direction = backward
					
				if particles.has_method("restart"):
					particles.restart()
				else:
					particles.emitting = true


func _should_apply_character_hit_feedback(damage_data: DamageData) -> bool:
	if not entity or not entity.is_in_group("character"):
		return false
	if character_hit_feedback_profile == null:
		return false
	if (
		character_hit_feedback_profile.忽略持续伤害反馈
		and damage_data != null
		and damage_data.suppress_hit_particles
	):
		return false
	return true


func _play_character_hit_feedback(damage_data: DamageData) -> void:
	if character_hit_feedback_profile == null:
		return
	var reaction_tier: int = _resolve_character_reaction_tier(damage_data)
	_play_character_hit_flash_sequence(reaction_tier)
	_play_character_hurt_sound()
	_emit_character_screen_shake(reaction_tier)


func _resolve_character_reaction_tier(damage_data: DamageData) -> int:
	var effect: HitEffectData = damage_data.hit_effect if damage_data != null else null
	return _resolve_effect_reaction_tier(effect)


func _play_character_hit_flash_sequence(reaction_tier: int) -> void:
	if character_hit_feedback_profile == null:
		return
	var flash_count: int = maxi(0, character_hit_feedback_profile.get_flash_count(reaction_tier))
	if flash_count <= 0:
		return
	var sprite: AnimatedSprite2D = get_sprite_node()
	if sprite == null or sprite.material == null:
		return
	if _character_hit_flash_tween != null and is_instance_valid(_character_hit_flash_tween):
		_character_hit_flash_tween.kill()
	_character_hit_flash_tween = create_tween()
	_set_hurt_shader_color(character_hit_feedback_profile.闪白颜色)
	for i in range(flash_count):
		_character_hit_flash_tween.tween_callback(Callable(self, "_set_hurt_shader_enabled").bind(true))
		_character_hit_flash_tween.tween_interval(character_hit_feedback_profile.闪白亮起时长秒)
		_character_hit_flash_tween.tween_callback(Callable(self, "_set_hurt_shader_enabled").bind(false))
		if i < flash_count - 1 and character_hit_feedback_profile.闪白熄灭间隔秒 > 0.0:
			_character_hit_flash_tween.tween_interval(character_hit_feedback_profile.闪白熄灭间隔秒)
	var flash_tw: Tween = _character_hit_flash_tween
	_character_hit_flash_tween.finished.connect(_on_character_hit_flash_tween_finished.bind(flash_tw), CONNECT_ONE_SHOT)


func _on_character_hit_flash_tween_finished(finished_tween: Tween) -> void:
	if _character_hit_flash_tween != finished_tween:
		return
	_character_hit_flash_tween = null
	_set_hurt_shader_enabled(false)
	_set_hurt_shader_color(_hurt_flash_default_color)


func _play_character_hurt_sound() -> void:
	if character_hit_feedback_profile == null:
		return
	var now_msec: int = Time.get_ticks_msec()
	var cooldown_msec: int = int(round(character_hit_feedback_profile.音效冷却秒 * 1000.0))
	if cooldown_msec > 0 and has_meta("_last_character_hurt_sound_msec"):
		var prev_msec: int = int(get_meta("_last_character_hurt_sound_msec"))
		if now_msec - prev_msec < cooldown_msec:
			return
	set_meta("_last_character_hurt_sound_msec", now_msec)
	var profile_sound: AudioConfig = character_hit_feedback_profile.受击音效
	if profile_sound:
		AudioEventBus.emit_request_play_sfx_sound(profile_sound, global_position)
	else:
		var fb: AudioConfig = _fallback_hurt_sound()
		if fb:
			AudioEventBus.emit_request_play_sfx_sound(fb, global_position)


func _emit_character_screen_shake(reaction_tier: int) -> void:
	if character_hit_feedback_profile == null:
		return
	var base_strength: float = _get_reaction_shake_intensity(reaction_tier)
	var duration: float = _get_reaction_shake_duration(reaction_tier)
	if base_strength <= 0.0 or duration <= 0.0:
		return
	var multiplier: float = character_hit_feedback_profile.get_camera_multiplier(reaction_tier)
	var final_strength: float = base_strength * multiplier
	if final_strength <= 0.0:
		return
	CombatEventBus.emit_screen_shake(final_strength, duration)


func _resolve_effect_reaction_tier(effect: HitEffectData) -> int:
	if effect == null:
		return HitEffectData.ReactionTier.LIGHT
	if effect.reaction_tier == HitEffectData.ReactionTier.AUTO:
		if OS.is_debug_build() and not effect.has_meta("_auto_reaction_tier_warned"):
			effect.set_meta("_auto_reaction_tier_warned", true)
			push_warning("[EntityVisual] HitEffectData still uses AUTO reaction tier: %s" % [effect.resource_path])
	return effect.resolve_effective_reaction_tier()


func _get_reaction_shake_intensity(reaction_tier: int) -> float:
	if hit_reaction_visual_profile and hit_reaction_visual_profile.has_method("get_shake_intensity"):
		return float(hit_reaction_visual_profile.call("get_shake_intensity", reaction_tier))
	return 4.0


func _get_reaction_shake_duration(reaction_tier: int) -> float:
	if hit_reaction_visual_profile and hit_reaction_visual_profile.has_method("get_shake_duration"):
		return float(hit_reaction_visual_profile.call("get_shake_duration", reaction_tier))
	return 0.12


func _get_reaction_flash_duration(reaction_tier: int) -> float:
	if hit_reaction_visual_profile and hit_reaction_visual_profile.has_method("get_flash_duration"):
		return float(hit_reaction_visual_profile.call("get_flash_duration", reaction_tier))
	return 0.12

## 公共视觉接口，供外部（如技能表现层）调用，避免直接耦合节点名
func get_weapon_node() -> Node2D:
	return get_node_or_null("Weapon") as Node2D

## 武器朝向：有攻击目标且处于 attack/chase 时朝向目标，否则保持场景中的初始角度。
## attack 时在触发时算一次目标朝向并缓存；chase 时每帧重算；支持动画驱动的挥砍偏移（RotationOffset）。
## 可选：离开 attack 后短暂保持瞄准角（[member 普攻后武器瞄准保持秒]），减轻高攻速下与 chase 跟瞄切换时的抖动。
func update_weapon_rotation() -> void:
	var weapon_node := get_weapon_node()
	if not weapon_node or not entity:
		return
	var target_entity: Node = _get_combat_target_entity()
	var state_machine: FiniteStateMachine = entity.get_component(FiniteStateMachine)
	var state_name: String = ""
	if state_machine and state_machine.current_state:
		state_name = str(state_machine.current_state.name).to_lower()

	var now_msec: int = Time.get_ticks_msec()

	# 离开 attack 时清空缓存，下次攻击再算一次
	if state_name != "attack":
		_attack_weapon_base_angle = NAN

	# 新一段普攻：取消「射后保持」
	if state_name == "attack":
		_weapon_aim_hold_until_msec = 0

	var hold_active: bool = weapon_aim_hold_after_attack_sec > 0.0 and now_msec < _weapon_aim_hold_until_msec

	var forward_corr: float = deg_to_rad(weapon_forward_offset_degrees)

	if target_entity and is_instance_valid(target_entity) and state_name == "attack":
		var target_pos: Vector2
		if target_entity.has_method("get_physics_position"):
			target_pos = target_entity.get_physics_position()
		else:
			target_pos = target_entity.global_position
		var from_pos: Vector2
		if entity.has_method("get_physics_position"):
			from_pos = entity.get_physics_position()
		else:
			from_pos = entity.global_position
		var global_dir := (target_pos - from_pos).normalized()
		if global_dir.length() < 0.01:
			weapon_node.rotation = _weapon_default_rotation + _reload_spin_extra
		else:
			if is_nan(_attack_weapon_base_angle):
				_attack_weapon_base_angle = atan2(global_dir.y, global_dir.x * scale.x) - forward_corr
			var base_angle: float = _attack_weapon_base_angle
			var offset: float = 0.0
			var offset_node: Node = weapon_node.get_node_or_null("RotationOffset")
			if offset_node and "rotation_offset" in offset_node:
				offset = offset_node.rotation_offset
			weapon_node.rotation = base_angle + offset + _reload_spin_extra
	elif hold_active:
		weapon_node.rotation = _weapon_aim_hold_rotation_snapshot + _reload_spin_extra
	elif target_entity and is_instance_valid(target_entity) and state_name == "chase":
		var target_pos_c: Vector2
		if target_entity.has_method("get_physics_position"):
			target_pos_c = target_entity.get_physics_position()
		else:
			target_pos_c = target_entity.global_position
		var from_pos_c: Vector2
		if entity.has_method("get_physics_position"):
			from_pos_c = entity.get_physics_position()
		else:
			from_pos_c = entity.global_position
		var global_dir_c := (target_pos_c - from_pos_c).normalized()
		if global_dir_c.length() < 0.01:
			weapon_node.rotation = _weapon_default_rotation + _reload_spin_extra
		else:
			var base_angle_c: float = atan2(global_dir_c.y, global_dir_c.x * scale.x) - forward_corr
			var offset_c: float = 0.0
			var offset_node_c: Node = weapon_node.get_node_or_null("RotationOffset")
			if offset_node_c and "rotation_offset" in offset_node_c:
				offset_c = offset_node_c.rotation_offset
			weapon_node.rotation = base_angle_c + offset_c + _reload_spin_extra
	else:
		_weapon_aim_hold_until_msec = 0
		weapon_node.rotation = _weapon_default_rotation + _reload_spin_extra


func _get_combat_target_entity() -> Node2D:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return null
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null or st.target_id == 0:
		return null
	var n: Node = CombatEntityRegistry.get_entity(st.target_id)
	return n as Node2D

func get_sprite_node() -> AnimatedSprite2D:
	return NodeUtils.get_child_of_type(self, AnimatedSprite2D, true) as AnimatedSprite2D

## 公共接口：控制武器显示隐藏（常用于技能状态）
func set_weapon_visible(p_visible: bool) -> void:
	var weapon = get_node_or_null("Weapon") as CanvasItem
	if weapon:
		weapon.visible = p_visible


func set_death_sequence_tint(active: bool) -> void:
	if _death_tint_active == active:
		if active:
			# 防御性处理：若外部状态残留导致重复进入死亡流程，仍强制重播死亡动画。
			_death_sequence_animation_locked = true
			_on_animation_requested("die", true)
		else:
			# 防御性处理：确保解锁后不会被高优先级状态卡住。
			_death_sequence_animation_locked = false
			_is_high_priority_playing = false
		return
	_death_tint_active = active
	_death_sequence_animation_locked = active
	var sprite: AnimatedSprite2D = get_sprite_node()
	if sprite:
		if active:
			_sprite_modulate_before_death_tint = sprite.modulate
			sprite.modulate = _DEATH_TINT_COLOR
			_on_animation_requested("die", true)
		else:
			sprite.modulate = _sprite_modulate_before_death_tint
			_is_high_priority_playing = false
	var weapon: CanvasItem = get_node_or_null("Weapon") as CanvasItem
	if weapon:
		if active:
			_weapon_modulate_before_death_tint = weapon.modulate
			_weapon_visible_before_death_tint = weapon.visible
			weapon.modulate = _DEATH_TINT_COLOR
			weapon.visible = false
		else:
			weapon.modulate = _weapon_modulate_before_death_tint
			weapon.visible = _weapon_visible_before_death_tint


## 断开与实体之间的动态信号连接，避免节点销毁后残留回调。
func _disconnect_entity_signals() -> void:
	if not entity:
		return
	if entity.health_changed.is_connected(_on_health_changed):
		entity.health_changed.disconnect(_on_health_changed)
	if entity.damaged.is_connected(_on_damaged):
		entity.damaged.disconnect(_on_damaged)
	if entity.died.is_connected(_on_died):
		entity.died.disconnect(_on_died)
	if entity.animation_requested.is_connected(_on_animation_requested):
		entity.animation_requested.disconnect(_on_animation_requested)
	if entity.fsm_state_changed.is_connected(_on_fsm_state_changed):
		entity.fsm_state_changed.disconnect(_on_fsm_state_changed)


## 断开 Sprite 与 WeaponAnimation 的回调连接。
func _disconnect_visual_node_signals() -> void:
	var sprite: AnimatedSprite2D = get_sprite_node()
	if sprite:
		if sprite.frame_changed.is_connected(_on_sprite_frame_changed):
			sprite.frame_changed.disconnect(_on_sprite_frame_changed)
		if sprite.has_signal("animation_finished") and sprite.animation_finished.is_connected(_on_animated_sprite_2d_animation_finished):
			sprite.animation_finished.disconnect(_on_animated_sprite_2d_animation_finished)
	if weapon_animation and weapon_animation.animation_finished.is_connected(_on_weapon_animation_finished):
		weapon_animation.animation_finished.disconnect(_on_weapon_animation_finished)


func _end_hurt_flash_shader() -> void:
	if _character_hit_flash_tween != null and is_instance_valid(_character_hit_flash_tween):
		return
	_set_hurt_shader_enabled(false)
	_set_hurt_shader_color(_hurt_flash_default_color)


func _set_hurt_shader_enabled(enabled: bool) -> void:
	if not is_instance_valid(self):
		return
	var s: AnimatedSprite2D = get_sprite_node()
	if s == null or not is_instance_valid(s) or s.material == null:
		return
	s.material.set_shader_parameter("is_hurt", enabled)


func _set_hurt_shader_color(color: Color) -> void:
	if not is_instance_valid(self):
		return
	var s: AnimatedSprite2D = get_sprite_node()
	if s == null or not is_instance_valid(s) or s.material == null:
		return
	s.material.set_shader_parameter("hurt_color", color)


func _queue_free_if_weakref_valid(wr: WeakRef) -> void:
	var n: Variant = wr.get_ref()
	if n is Node and is_instance_valid(n):
		(n as Node).queue_free()
