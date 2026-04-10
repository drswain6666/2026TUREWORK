## 表现中介基类 (Visual Bridge Base)
## 负责监听 Entity 的状态变化并驱动视觉效果（动画、粒子、声音等），实现逻辑与表现的分离。
class_name EntityVisual
extends Node2D

const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
@onready var weapon_animation: AnimationPlayer = get_node_or_null("WeaponAnimation")

## 是否正在播放高优先级动画（如受击/死亡）
var _is_high_priority_playing: bool = false

## 武器贴图中「尖端 / 瞄准方向」相对 [Weapon] 节点局部 **+X 轴**的逆时针偏角（度）。
## 横版贴图（头朝右、与 +X 一致）填 **0**；斜向美术（头朝右下，常见约 +45°）填 **45**。
## 追击 / 普攻指向敌人时：`weapon.rotation = atan2(目标方向) - deg_to_rad(本值)`，再叠加挥砍 [RotationOffset]。
@export var weapon_forward_offset_degrees: float = 45.0

## 武器在场景中的初始旋转（非攻击状态下保持此角度）
var _weapon_default_rotation: float = 0.0

## 换弹期间每帧叠加的转角（弧度/秒），表现为快速转枪；换弹一结束即清零，避免大角度靠衰减「转个不停」。
@export var reload_weapon_spin_radians_per_second: float = 30.0
var _reload_spin_extra: float = 0.0

## 本段攻击使用的朝向角（触发攻击时算一次，离开 attack 时清空，避免每帧重算）
var _attack_weapon_base_angle: float = NAN

## 帧事件映射表 (Frame-Event Mapping)
## 格式: { "动画名": { 帧序号: "事件名" } }
## 例如: { "slash": { 3: "impact" } }
var frame_event_map: Dictionary = {}
@export var hurt_sound: AudioConfig = preload("res://resources/audio/configs/entity_hurt_common.tres")

## 受击抖动应回到的本地坐标（场景里 Visual 相对父节点的默认位移）。多段 tween 重叠时若每次以「当前 position」为原点回弹，会累计偏移，导致贴图与影子、技能特效错位。
var _hurt_shake_rest_position: Vector2 = Vector2.ZERO
var _hurt_shake_tween: Tween = null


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
	if sprite and sprite.material:
		sprite.material = sprite.material.duplicate()
		# 启用默认的黑色常驻描边
		sprite.material.set_shader_parameter("base_outline_width", 1.0)
		sprite.material.set_shader_parameter("base_outline_color", Color.BLACK)

func _on_animation_requested(anim_name: String, is_high_priority: bool) -> void:
	if _is_high_priority_playing and not is_high_priority:
		return
	
	_is_high_priority_playing = is_high_priority
	_play_visual_animation(anim_name)

func _on_fsm_state_changed(new_state: String, _old_state: String) -> void:
	if _is_high_priority_playing:
		return
		
	# 默认行为：尝试直接播放同名动画
	# 例如 State 叫 "idle"，就播放 "idle" 动画
	_play_visual_animation(new_state)
	
	# 如果回到基础状态，尝试重置武器动画
	if weapon_animation and weapon_animation.has_animation("RESET"):
		weapon_animation.play("RESET")

func _play_visual_animation(_anim_name: String) -> void:
	# 子类实现具体播放逻辑 (Sprite or AnimationPlayer)
	pass

## 播放武器专门的动画（由 WeaponAnimation 提供）
func play_weapon_animation(anim_name: String) -> void:
	if weapon_animation and weapon_animation.has_animation(anim_name):
		weapon_animation.play(anim_name)

func _on_animated_sprite_2d_animation_finished() -> void:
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


func _on_damaged(amount: float, damage_data: DamageData = null) -> void:
	# 触发受击视觉反馈（闪白、抖动、定向粒子）
	_show_hurt_effect(damage_data)
	if hurt_sound:
		AudioEventBus.emit_request_play_sfx_sound(hurt_sound, global_position)
	
	# 纯击退/0 伤结算仍会走 damaged（僵直、击退、受击表现），但不弹伤害数字
	if amount > 0.0:
		var spawn_pos: Vector2 = global_position + Vector2(0, -20)
		if damage_data != null and damage_data.is_critical:
			FloatText.show_critical_damage_text(str(amount), spawn_pos)
		else:
			FloatText.show_damage_text(str(amount), spawn_pos)


func _on_died(_entity: Node) -> void:
	_on_animation_requested("die", true)

func _show_hurt_effect(damage_data: DamageData = null) -> void:
	# 获取打击配置（如果没有则使用默认值）
	var effect: HitEffectData = damage_data.hit_effect if damage_data and damage_data.hit_effect else null
	var shake_val: float = effect.shake_intensity if effect else 4.0
	var shake_dur: float = effect.shake_duration if effect else 0.12
	var flash_dur: float = effect.hit_flash_duration if effect else 0.12

	# 1. Shader 闪白反馈（勿在 lambda 中捕获 sprite：对象释放后会出现 “Lambda capture was freed”）
	var sprite: AnimatedSprite2D = get_sprite_node()
	if sprite and sprite.material:
		sprite.material.set_shader_parameter("is_hurt", true)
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

## 公共视觉接口，供外部（如技能表现层）调用，避免直接耦合节点名
func get_weapon_node() -> Node2D:
	return get_node_or_null("Weapon") as Node2D

## 武器朝向：有攻击目标且处于 attack/chase 时朝向目标，否则保持场景中的初始角度。
## attack 时在触发时算一次目标朝向并缓存；chase 时每帧重算；支持动画驱动的挥砍偏移（RotationOffset）。
func update_weapon_rotation() -> void:
	var weapon_node := get_weapon_node()
	if not weapon_node or not entity:
		return
	var target_entity: Node = _get_combat_target_entity()
	var state_machine: FiniteStateMachine = entity.get_component(FiniteStateMachine)
	var state_name: String = ""
	if state_machine and state_machine.current_state:
		state_name = str(state_machine.current_state.name).to_lower()

	# 离开 attack 时清空缓存，下次攻击再算一次
	if state_name != "attack":
		_attack_weapon_base_angle = NAN

	if target_entity and is_instance_valid(target_entity) and (state_name == "attack" or state_name == "chase"):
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
			return

		var base_angle: float
		var forward_corr: float = deg_to_rad(weapon_forward_offset_degrees)
		if state_name == "attack":
			# 攻击时只算一次目标朝向并缓存
			if is_nan(_attack_weapon_base_angle):
				_attack_weapon_base_angle = atan2(global_dir.y, global_dir.x * scale.x) - forward_corr
			base_angle = _attack_weapon_base_angle
		else:
			base_angle = atan2(global_dir.y, global_dir.x * scale.x) - forward_corr

		var offset: float = 0.0
		var offset_node: Node = weapon_node.get_node_or_null("RotationOffset")
		if offset_node and "rotation_offset" in offset_node:
			offset = offset_node.rotation_offset
		weapon_node.rotation = base_angle + offset + _reload_spin_extra
	else:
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
	if not is_instance_valid(self):
		return
	var s: AnimatedSprite2D = get_sprite_node()
	if s == null or not is_instance_valid(s) or s.material == null:
		return
	s.material.set_shader_parameter("is_hurt", false)


func _queue_free_if_weakref_valid(wr: WeakRef) -> void:
	var n: Variant = wr.get_ref()
	if n is Node and is_instance_valid(n):
		(n as Node).queue_free()
