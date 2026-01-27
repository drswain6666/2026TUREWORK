## 斩击表现 (Slash Manifest)
##
## 近战斩击技能的视觉表现，继承自 [AbilityManifest]。
## [br]包含动画播放、Hitbox 生成和帧同步判定。
## [br][br]
## [b]特性：[/b]
## [br]• 支持帧同步判定（根据动画帧开关 Hitbox）
## [br]• 支持手动控制（通过 Ability 的 hitbox_toggle）
## [br]• 自动朝向目标或施法者朝向
class_name SlashManifest
extends AbilityManifest

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox_spawner: HitboxSpawner = $HitboxSpawner

## 旋转偏移角度（弧度）
@export var rotation_offset: float = 0.0

## 帧同步配置：在哪一帧开启碰撞盒
@export var active_frame_start: int = 1

## 帧同步配置：在哪一帧关闭碰撞盒
@export var active_frame_end: int = 4

## 手动控制配置：是否使用 Ability 的 hitbox_toggle 来控制
@export var use_manual_hitbox_control: bool = true

var generated_hitbox: Hitbox # 运行时生成的 Hitbox 引用
var _ability_ref: Ability = null

func _ready() -> void:
	# 由于 Hitbox 是动态生成的，这里初始时不处理 generated_hitbox
	
	if animated_sprite:
		if not use_manual_hitbox_control:
			animated_sprite.frame_changed.connect(_on_frame_changed)
			
		# 修正：直接连接 animation_finished 到 _finish_attack，移除 _process 中的判断
		animated_sprite.animation_finished.connect(_finish_attack)

func _on_frame_changed() -> void:
	if not generated_hitbox or use_manual_hitbox_control: return
	
	var current_frame = animated_sprite.frame
	
	# 在指定帧范围内激活碰撞盒
	var is_active = current_frame >= active_frame_start and current_frame <= active_frame_end
	_set_hitbox_active(is_active)

func _on_hitbox_toggle_changed(state: bool):
	_set_hitbox_active(state)

func _set_hitbox_active(active: bool):
	if generated_hitbox:
		generated_hitbox.monitorable = active
		generated_hitbox.monitoring = active

func _activate(context: AbilityContext):
	_ability_ref = context.ability
	if use_manual_hitbox_control and _ability_ref:
		_ability_ref.hitbox_toggle_changed.connect(_on_hitbox_toggle_changed)
		# 同步初始状态
		_set_hitbox_active(_ability_ref.hitbox_toggle)

	# 统一朝向逻辑：优先看向目标列表的首个目标，如果没有目标则看向施法者的逻辑朝向
	var look_direction = context.caster.facing_direction
	if context.targets.size() > 0:
		var first_target = context.targets[0]
		var target_pos: Vector2
		if first_target is Node2D:
			target_pos = first_target.global_position
		else:
			target_pos = first_target
		look_direction = (target_pos - global_position).normalized()
	
	if look_direction.length() > 0.1:
		rotation = look_direction.angle()

	# 现在的逻辑：配置 Spawner -> 生成 Hitbox
	if hitbox_spawner:
		# 动态获取施法者阵营
		var caster_team = "Neutral"
		var hurtbox = context.caster.get_component(Hurtbox)
		if hurtbox:
			caster_team = hurtbox.team
		elif context.caster.is_in_group("character"):
			caster_team = "Character"
		elif context.caster.is_in_group("enemy"):
			caster_team = "Enemy"
		
		# 执行生成，直接传递 ability 引用确保能正确获取 damage_strategy
		generated_hitbox = hitbox_spawner.spawn_hitbox(caster_team, context.ability)
		
		# 连接命中信号以触发 ability_hit
		if generated_hitbox:
			generated_hitbox.hit_hurtbox.connect(_on_hitbox_hit)
		
		# 初始状态同步（生成后立即应用当前的帧逻辑）
		_on_frame_changed()


## Hitbox 命中回调：通知技能
func _on_hitbox_hit(hurtbox: Hurtbox) -> void:
	if hurtbox.entity and _ability_ref and context:
		_ability_ref.ability_hit.emit(hurtbox.entity, context)

## 停用斩击表现
## [br]断开信号连接并销毁节点。
func deactivate() -> void:
	if _ability_ref and _ability_ref.hitbox_toggle_changed.is_connected(_on_hitbox_toggle_changed):
		_ability_ref.hitbox_toggle_changed.disconnect(_on_hitbox_toggle_changed)
	
	# 直接清理（如需收尾动画，可在此处添加逻辑后延迟 queue_free）
	queue_free()

func _finish_attack():
	queue_free()
