## 表现中介基类 (Visual Bridge Base)
## 负责监听 Entity 的状态变化并驱动视觉效果（动画、粒子、声音等），实现逻辑与表现的分离。
class_name EntityVisual
extends Node2D

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
@onready var weapon_animation: AnimationPlayer = get_node_or_null("WeaponAnimation")

var _is_high_priority_playing: bool = false

## 帧事件映射表 (Frame-Event Mapping)
## 格式: { "动画名": { 帧序号: "事件名" } }
## 例如: { "slash": { 3: "impact" } }
var frame_event_map: Dictionary = {}

## Buff 标签显示相关
var _buff_labels_container: VBoxContainer
var _buff_labels: Dictionary = {}  # { buff_id: Label }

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
	# 延迟执行，确保父节点 Entity._ready 已完成（BuffComponent 已创建）
	call_deferred("_setup_buff_labels")


func _process(_delta: float) -> void:
	# 更新 buff 标签位置（因为 top_level = true，需要手动跟随实体）
	if _buff_labels_container and entity:
		_buff_labels_container.global_position = entity.global_position + Vector2(-20, -40)


## 设置高光显示
func set_highlight(active: bool) -> void:
	var sprite = get_node_or_null("AnimatedSprite2D")
	if sprite:
		if sprite.material:
			sprite.material.set_shader_parameter("is_highlighted", active)
			# print("[%s] Shader parameter is_highlighted set to: %s" % [entity.name if entity else name, active])
		else:
			# print("[%s] Sprite found but has NO material!" % [entity.name if entity else name])
			pass
	else:
		# print("[%s] AnimatedSprite2D NOT found in Visual!" % [entity.name if entity else name])
		pass

func _on_sprite_frame_changed() -> void:
	var sprite = get_sprite_node()
	if not sprite: return
	
	var anim = sprite.animation
	var frame = sprite.frame
	
	if frame_event_map.has(anim):
		var events = frame_event_map[anim]
		if events.has(frame):
			trigger_visual_event(events[frame])

func _setup_visual() -> void:
	# 关键修复：物理复制材质，防止所有实例共享同一个 ShaderMaterial 导致“一被打全闪红”
	var sprite = get_node_or_null("AnimatedSprite2D")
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

## 供外部（如 AnimationPlayer 的方法轨道）调用，用于同步逻辑事件
func trigger_visual_event(event_name: String) -> void:
	if entity:
		entity.visual_event.emit(event_name)

func _on_health_changed(_current: float, _max: float) -> void:
	pass

func _on_damaged(amount: float, damage_data: DamageData = null) -> void:
	# 触发受击视觉反馈（闪白、抖动、定向粒子）
	_show_hurt_effect(damage_data)
	
	# 表现层决定飘字位置：在实体中心点上方浮动
	var spawn_pos = global_position + Vector2(0, -20)
	var color = entity.stats.damage_text_color if entity.stats else Color.WHITE
	FloatText.show_damage_text(str(amount), spawn_pos, color)

func _on_died(_entity: Node) -> void:
	_on_animation_requested("die", true)

func _show_hurt_effect(damage_data: DamageData = null) -> void:
	# 获取打击配置（如果没有则使用默认值）
	var effect: HitEffectData = damage_data.hit_effect if damage_data and damage_data.hit_effect else null
	var shake_val: float = effect.shake_intensity if effect else 4.0
	var shake_dur: float = effect.shake_duration if effect else 0.12
	var flash_dur: float = effect.hit_flash_duration if effect else 0.12

	# 1. Shader 闪白反馈
	var sprite = get_node_or_null("AnimatedSprite2D")
	if sprite and sprite.material:
		sprite.material.set_shader_parameter("is_hurt", true)
		get_tree().create_timer(flash_dur).timeout.connect(func(): sprite.material.set_shader_parameter("is_hurt", false))

	# 2. 快速抖动反馈 (Hit Shake)
	var tween = create_tween()
	var original_pos = position
	var shake_offset = Vector2(randf_range(-shake_val, shake_val), randf_range(-shake_val*0.5, shake_val*0.5))
	tween.tween_property(self, "position", original_pos + shake_offset, shake_dur * 0.33)
	tween.tween_property(self, "position", original_pos - shake_offset * 0.5, shake_dur * 0.33)
	tween.tween_property(self, "position", original_pos, shake_dur * 0.33)

	# 3. 定向粒子噴出 (Directional Hit Particles)
	# 检查是否需要生成覆盖型的专用特效粒子
	if effect and effect.override_particles and effect.hit_particle_scene:
		var scene_instance = effect.hit_particle_scene.instantiate()
		if scene_instance is Node2D:
			add_child(scene_instance)
			scene_instance.global_position = global_position
			if scene_instance.has_method("restart"): scene_instance.restart()
			# 自动清理：如果场景里没有自销毁逻辑，简单延迟后删除
			get_tree().create_timer(2.0).timeout.connect(func(): scene_instance.queue_free())
	else:
		# 播放通用受击粒子
		var particles = NodeUtils.get_child_of_type(self, CPUParticles2D, true)
		if particles is CPUParticles2D:
			if damage_data and damage_data.direction.length() > 0.1:
				var hit_dir = damage_data.direction
				hit_dir.x *= sign(scale.x)
				particles.direction = hit_dir
			else:
				var backward = -entity.facing_direction if entity else Vector2.UP
				backward.x *= sign(scale.x)
				particles.direction = backward
				
			if particles.has_method("restart"):
				particles.restart()
			else:
				particles.emitting = true

## 公共视觉接口，供外部（如技能表现层）调用，避免直接耦合节点名
func get_weapon_node() -> Node2D:
	return get_node_or_null("Weapon") as Node2D

func get_sprite_node() -> AnimatedSprite2D:
	return NodeUtils.get_child_of_type(self, AnimatedSprite2D, true) as AnimatedSprite2D

## 公共接口：控制武器显示隐藏（常用于技能状态）
func set_weapon_visible(p_visible: bool) -> void:
	var weapon = get_node_or_null("Weapon") as CanvasItem
	if weapon:
		weapon.visible = p_visible


# ========== Buff 标签显示 ==========

## 初始化 Buff 标签容器并连接信号
func _setup_buff_labels() -> void:
	if not entity:
		return
	
	# 创建标签容器（位于实体头顶）
	_buff_labels_container = VBoxContainer.new()
	_buff_labels_container.name = "BuffLabels"
	# 设置容器位置（头顶上方）
	_buff_labels_container.position = Vector2(-50, -60)
	_buff_labels_container.size = Vector2(100, 0)
	# 设置对齐方式
	_buff_labels_container.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_buff_labels_container)
	
	# 连接 BuffComponent 信号
	var buff_comp = entity.get_component(BuffComponent) if entity.has_method("get_component") else null
	if buff_comp:
		if not buff_comp.buff_applied.is_connected(_on_buff_applied_visual):
			buff_comp.buff_applied.connect(_on_buff_applied_visual)
		if not buff_comp.buff_removed.is_connected(_on_buff_removed_visual):
			buff_comp.buff_removed.connect(_on_buff_removed_visual)


## Buff 应用时创建标签
func _on_buff_applied_visual(buff_id: StringName, instance: BuffInstance) -> void:
	if not _buff_labels_container:
		return
	
	# 隐藏类型的 Buff 不显示
	if instance.buff_data.buff_type == BuffData.BuffType.HIDDEN:
		return
	
	# 如果已存在则跳过（堆叠情况）
	if _buff_labels.has(buff_id):
		return
	
	# 创建标签（完全复制 FloatText.show_damage_text 的写法）
	var label := Label.new()
	label.name = str(buff_id)
	label.text = instance.buff_data.buff_name
	label.z_index = 1000
	
	label.label_settings = LabelSettings.new()
	
	var damage_font = null
	if ResourceLocator.manifest:
		damage_font = ResourceLocator.manifest.damage_font
	
	# 用大字体渲染，再缩小显示，保持清晰
	# font_size=100, scale=0.10 → 最终约10像素大小
	label.label_settings.font_size = 100
	label.scale = Vector2(0.10, 0.10)
	label.label_settings.outline_size = 8
	label.label_settings.outline_color = Color.BLACK
	label.label_settings.font = damage_font
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	
	# 根据 Buff 类型设置颜色
	if instance.buff_data.buff_type == BuffData.BuffType.DEBUFF:
		label.label_settings.font_color = Color.INDIAN_RED
	else:
		label.label_settings.font_color = Color.LIME_GREEN
	
	_buff_labels_container.add_child(label)
	_buff_labels[buff_id] = label


## Buff 移除时销毁标签
func _on_buff_removed_visual(buff_id: StringName) -> void:
	if _buff_labels.has(buff_id):
		var label = _buff_labels[buff_id]
		if is_instance_valid(label):
			label.queue_free()
		_buff_labels.erase(buff_id)
