## 表现中介基类 (Visual Bridge Base)
## 负责监听 Entity 的状态变化并驱动视觉效果（动画、粒子、声音等），实现逻辑与表现的分离。
class_name EntityVisual
extends Node2D

@onready var entity: Entity = owner if owner is Entity else get_parent() as Entity
@onready var weapon_animation: AnimationPlayer = get_node_or_null("WeaponAnimation")

var _is_high_priority_playing: bool = false

## 帧事件映射表 (Frame-Event Mapping)
## 格式: { "动画名": { 帧序号: "事件名" } }
## 例如: { "slash": { 3: "impact" } }
var frame_event_map: Dictionary = {}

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
	_show_hurt_effect()

func _on_damaged(amount: float) -> void:
	# 表现层决定飘字位置：在实体中心点上方浮动
	var spawn_pos = global_position + Vector2(0, -20)
	var color = entity.stats.damage_text_color if entity.stats else Color.WHITE
	FloatText.show_damage_text(str(amount), spawn_pos, color)

func _on_died(_entity: Entity) -> void:
	_on_animation_requested("die", true)

func _show_hurt_effect() -> void:
	# 查找可能存在的精灵并设置 Shader 参数
	var sprite = get_node_or_null("AnimatedSprite2D")
	if sprite and sprite.material:
		sprite.material.set_shader_parameter("is_hurt", true)
		await get_tree().create_timer(0.1).timeout
		sprite.material.set_shader_parameter("is_hurt", false)

## 公共视觉接口，供外部（如技能表现层）调用，避免直接耦合节点名
func get_weapon_node() -> Node2D:
	return get_node_or_null("Weapon") as Node2D

func get_sprite_node() -> AnimatedSprite2D:
	return get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D

## 公共接口：控制武器显示隐藏（常用于技能状态）
func set_weapon_visible(p_visible: bool) -> void:
	var weapon = get_node_or_null("Weapon") as CanvasItem
	if weapon:
		weapon.visible = p_visible
