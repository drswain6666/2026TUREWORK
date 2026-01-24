class_name SlashManifest
extends AbilityManifest

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox_spawner: HitboxSpawner = $HitboxSpawner
@export var rotation_offset: float = 0.0

## 帧同步配置：在那一帧开启碰撞盒，在那一帧关闭
@export var active_frame_start: int = 1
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
		if context.ability.stats:
			# 只读取数值强度相关参数，形状参数(Radius, Angle等)直接使用场景中的配置
			hitbox_spawner.damage = context.ability.stats.parameters.get("damage", 10.0)
			hitbox_spawner.knockback = context.ability.stats.parameters.get("knockback", 0.0)
				
		# 动态获取施法者阵营
		var caster_team = "Neutral"
		if context.caster.hurtbox:
			caster_team = context.caster.hurtbox.team
		elif context.caster.is_in_group("player"):
			caster_team = "Player"
		elif context.caster.is_in_group("enemy"):
			caster_team = "Enemy"
		
		# 执行生成，Spawner 会根据内部的 target_mode 自动处理逻辑
		generated_hitbox = hitbox_spawner.spawn_hitbox(caster_team)
		
		# 初始状态同步（生成后立即应用当前的帧逻辑）
		_on_frame_changed()

func deactivate():
	if _ability_ref and _ability_ref.hitbox_toggle_changed.is_connected(_on_hitbox_toggle_changed):
		_ability_ref.hitbox_toggle_changed.disconnect(_on_hitbox_toggle_changed)
		
	# 可以在这里播放收尾动画，或者直接销毁
	if animated_sprite:
		# 如果有收尾动画可以播放，否则直接清理
		queue_free()
	else:
		queue_free()

func _finish_attack():
	queue_free()
