class_name ProjectileManifest
extends AbilityManifest

@export var damage = 10.0
@export var speed: float = 20.0
@export var target_group: String
@export var max_distance: float = 1000.0
@export var rotating: bool = false
@export var rotation_speed: float = 180.0 # 每秒旋转角度，单位度
@export var hit_sound: AudioConfig
## 命中时应用的 Buff（可选）
@export var hit_buff: BuffData

var current_dir: Vector2 = Vector2.ZERO
var current_distance: float = 0.0

signal projectile_hit(target: Node)
signal projectile_fired()

func activate(p_context: AbilityContext):
	# 保存上下文到成员变量（基类定义）
	context = p_context
	projectile_fired.emit()
	
	# 从 Stats 读取最新属性覆盖默认值
	if p_context.ability.stats:
		damage = p_context.ability.stats.parameters.get("damage", damage)
		speed = p_context.ability.stats.parameters.get("speed", speed)
	
	# 获取施法者阵营
	var caster_team = "Neutral"
	var hurtbox = p_context.caster.get_component(Hurtbox)
	if hurtbox:
		caster_team = hurtbox.team
	elif p_context.caster.is_in_group("player"):
		caster_team = "Player"
	elif p_context.caster.is_in_group("enemy"):
		caster_team = "Enemy"
	
	# 新逻辑：优先寻找 HitboxSpawner
	var spawner = get_node_or_null("HitboxSpawner")
	var active_hitbox: Hitbox = null
	
	if spawner and spawner is HitboxSpawner:
		# 生成 Hitbox (HitboxSpawner 会自动向上通过 context 寻找 DamageComponent 等数据)
		active_hitbox = spawner.spawn_hitbox(caster_team)
	else:
		# 兼容旧逻辑：寻找现成的 Hitbox 节点
		var hitbox = get_node_or_null("Hitbox")
		if hitbox and hitbox is Hitbox:
			active_hitbox = hitbox
			active_hitbox.damage_amount = damage
			active_hitbox.team = caster_team # 使用统一生成的阵营逻辑

	# 连接命中信号用于销毁
	if active_hitbox:
		active_hitbox.hit_hurtbox.connect(_on_hitbox_hit)

	if p_context.targets.size() > 0:
		var target_pos = p_context.get_target_position(0)
		current_dir = (target_pos - global_position).normalized()
		look_at(target_pos)

func _process(delta: float) -> void:
		var movement = current_dir * speed * delta
		current_distance += movement.length()
		global_position += movement

		if rotating:
			rotate(deg_to_rad(rotation_speed * delta))

		if current_distance >= max_distance:
			queue_free()


func _on_hitbox_hit(_hurtbox: Hurtbox) -> void:
	# 表现：发射信号（可用于触发爆炸特效、打击音效等）
	# 注意：这里的 target 我们可以从 hurtbox.entity 获取
	if _hurtbox.entity:
		projectile_hit.emit(_hurtbox.entity)
		# 应用命中 Buff（如果配置了）
		_apply_hit_buff(_hurtbox.entity)
		# 通知技能命中（用于 AbilityOnHitApplyBuff 等组件）
		_notify_ability_hit(_hurtbox.entity)
	
	# 如果有简单音效配置，直接播放
	if hit_sound != null:
		AudioController.play(hit_sound, global_position)
	
	# 销毁
	queue_free()


## 对目标应用命中 Buff
func _apply_hit_buff(target: Node) -> void:
	if not hit_buff:
		return
	
	if not target.has_method("get_component"):
		return
	
	var buff_comp = target.get_component(BuffComponent)
	if buff_comp:
		# 使用投射物的 context.caster 作为来源
		var source: Node = null
		if context:
			source = context.caster
		buff_comp.apply_buff(hit_buff, source)


## 通知技能命中（触发 Ability.ability_hit 信号）
func _notify_ability_hit(target: Node) -> void:
	if context and context.ability:
		context.ability.ability_hit.emit(target, context)

func _on_area_2d_area_entered(area: Area2D) -> void:
	var target_entity = NodeUtils.get_first_parent_of_type(area, Entity)

	if target_entity != null and target_entity.is_in_group(target_group):
		_handle_impact(target_entity)

func _handle_impact(target: Node) -> void:
	# 核心修复：移除直接扣血逻辑，现在由 Hitbox 统一负责伤害结算（包含推力、特效等数据）
	# target.apply_damage(damage) 
	
	# 表现：发射信号（可用于触发爆炸特效、打击音效等）
	projectile_hit.emit(target)
	
	# 如果有简单音效配置，直接播放（或由表现层监听信号播放）
	if hit_sound != null:
		AudioController.play(hit_sound, global_position)
	
	# 销毁
	queue_free()
