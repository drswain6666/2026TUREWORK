class_name SlashManifest
extends AbilityManifest

# static静态变量，所有实例共享（内存中只有一份）,程序运行期间一直存在
static var alternate_slash: bool = true

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox_spawner: HitboxSpawner = $HitboxSpawner
@export var rotation_offset: float = 0.0

## 帧同步配置：在那一帧开启碰撞盒，在那一帧关闭
@export var active_frame_start: int = 1
@export var active_frame_end: int = 4

var cloned_weapon: Node2D
var _original_weapon: Node2D
var generated_hitbox: Hitbox # 运行时生成的 Hitbox 引用

func _ready() -> void:
	# 由于 Hitbox 是动态生成的，这里初始时不处理 generated_hitbox
	
	if animated_sprite:
		animated_sprite.frame_changed.connect(_on_frame_changed)
		# 修正：直接连接 animation_finished 到 _finish_attack，移除 _process 中的判断
		animated_sprite.animation_finished.connect(_finish_attack)

func _on_frame_changed() -> void:
	if not generated_hitbox: return
	
	var current_frame = animated_sprite.frame
	
	# 在指定帧范围内激活碰撞盒
	var is_active = current_frame >= active_frame_start and current_frame <= active_frame_end
	generated_hitbox.monitorable = is_active
	generated_hitbox.monitoring = is_active
	
	# 调试：可以通过颜色反馈
	# hitbox.debug_color = Color(1, 0, 0, 0.5) if is_active else Color(0, 1, 0, 0.5)

func _activate(context: AbilityContext):
	var mouse_pos = get_viewport().get_camera_2d().get_global_mouse_position()
	look_at(mouse_pos)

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

	# 交替挥砍武器方向
	alternate_slash = not alternate_slash
	animated_sprite.flip_v = alternate_slash

	var visual = context.caster.get_visual()
	if visual:
		_original_weapon = visual.get_weapon_node()

	# 给武器添加一个偏移量
	if _original_weapon != null:
		_original_weapon.hide()
		var base_angle = (mouse_pos - _original_weapon.global_position).angle()
		var offset_rad = deg_to_rad(rotation_offset)

		# 交替挥砍武器方向
		if not animated_sprite.flip_v:
			offset_rad = -offset_rad

		var weapon_angle = base_angle + offset_rad
		var weapon_direction = Vector2(cos(weapon_angle), sin(weapon_angle))

		cloned_weapon = _original_weapon.duplicate() as Node2D
		cloned_weapon.show()
		context.caster.add_child(cloned_weapon)

		# 给武器加上远离角色30的偏移
		cloned_weapon.global_position = context.caster.global_position + weapon_direction * 30

		cloned_weapon.rotation = weapon_angle + PI / 2

func _finish_attack():
	if is_instance_valid(_original_weapon):
		_original_weapon.show()
		
	if cloned_weapon:
		cloned_weapon.queue_free()
		
	queue_free()
