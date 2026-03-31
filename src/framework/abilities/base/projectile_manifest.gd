## 投射物表现 (Projectile Manifest)
##
## 投射物技能（火球、箭矢等）的视觉表现基类。
## [br]继承自 [AbilityManifest]，处理投射物的移动、命中和销毁。
## [br][br]
## [b]数据边界：[/b]飞行速度、最大距离、旋转等由本场景 [code]@export[/code] 配置，策划改子弹即打开对应 Manifest 场景。[b]不在[/b]此从 [AbilityStats.parameters] 覆盖运动参数。伤害结算仍走技能的 [member AbilityStats.damage_strategy]（经 [HitboxSpawner] 注入 Hitbox），与技能等级表一致。
## [br][br]
## [b]特性：[/b]
## [br]• 沿直线飞行直到命中目标或达到最大距离
## [br]• 支持旋转飞行效果
## [br]• 命中时自动施加 Buff（可选）
## [br]• 触发 Ability.ability_hit 信号
class_name ProjectileManifest
extends AbilityManifest

## 伤害数值
@export var damage: float = 10.0

## 飞行速度（像素/秒）
@export var speed: float = 20.0

## 兼容旧场景字段（已弃用）：当前命中逻辑由 Hitbox/HitboxSpawner 负责，不再使用 target_group。
@export var target_group: String = ""

## 最大飞行距离（超过后自动销毁）
@export var max_distance: float = 1000.0

## 是否在飞行时旋转
@export var rotating: bool = false

## 旋转速度（度/秒）
@export var rotation_speed: float = 180.0

## 命中音效配置
@export var hit_sound: AudioConfig

## 命中时应用的 Buff（可选）
@export var hit_buff: BuffData
## 命中Buff前置技能ID（可选）：当配置后，只有施法者该技能等级达到要求才会附带 hit_buff
@export var hit_buff_required_skill_id: StringName = &""
## 命中Buff前置技能最低等级（与 hit_buff_required_skill_id 搭配使用）
@export var hit_buff_required_skill_level: int = 1

## 当前飞行方向
var current_dir: Vector2 = Vector2.ZERO

## 已飞行距离
var current_distance: float = 0.0

## 投射物命中目标时触发
signal projectile_hit(target: Node)

## 投射物发射时触发
signal projectile_fired()


func activate(p_context: AbilityContext) -> void:
	# 保存上下文到成员变量（基类定义）
	context = p_context
	projectile_fired.emit()
	
	# 获取施法者阵营
	var caster_team: String = "Neutral"
	var hurtbox: Hurtbox = p_context.caster.get_component(Hurtbox)
	if hurtbox:
		caster_team = hurtbox.team
	elif p_context.caster.is_in_group("character"):
		caster_team = "Character"
	elif p_context.caster.is_in_group("enemy"):
		caster_team = "Enemy"
	
	# 新逻辑：优先寻找 HitboxSpawner
	var spawner: HitboxSpawner = get_node_or_null("HitboxSpawner")
	var active_hitbox: Hitbox = null
	
	if spawner and spawner is HitboxSpawner:
		# 生成 Hitbox 并传入 ability，供 Spawner 注入 damage_strategy 与 HitEffectComponent（子弹类打击与近战一致，可配置受击效果）
		active_hitbox = spawner.spawn_hitbox(caster_team, p_context.ability)
	else:
		# 兼容旧逻辑：寻找现成的 Hitbox 节点
		var hitbox: Hitbox = get_node_or_null("Hitbox")
		if hitbox and hitbox is Hitbox:
			active_hitbox = hitbox
			active_hitbox.damage_amount = damage
			active_hitbox.team = caster_team

	# 连接命中信号用于销毁
	if active_hitbox:
		active_hitbox.hit_hurtbox.connect(_on_hitbox_hit)

	if p_context.targets.size() > 0:
		var target_pos: Vector2 = p_context.get_target_position(0)
		# 防御性检查：确保目标位置有效
		if target_pos == Vector2.INF:
			push_warning("[ProjectileManifest] 目标位置无效，使用施法者朝向作为方向")
			current_dir = p_context.caster.facing_direction if p_context.caster else Vector2.RIGHT
		else:
			current_dir = (target_pos - global_position).normalized()
			look_at(target_pos)


func _process(delta: float) -> void:
	var movement: Vector2 = current_dir * speed * delta
	current_distance += movement.length()
	global_position += movement

	if rotating:
		rotate(deg_to_rad(rotation_speed * delta))

	if current_distance >= max_distance:
		queue_free()


func _on_hitbox_hit(_hurtbox: Hurtbox) -> void:
	# 表现：发射信号（可用于触发爆炸特效、打击音效等）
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
	if not _can_apply_hit_buff():
		return
	
	if not target.has_method("get_component"):
		return
	
	var buff_comp: BuffComponent = target.get_component(BuffComponent)
	if buff_comp:
		# 使用投射物的 context.caster 作为来源
		var source: Node = null
		if context:
			source = context.caster
		buff_comp.apply_buff(hit_buff, source)


func _can_apply_hit_buff() -> bool:
	if hit_buff_required_skill_id.is_empty():
		return true
	if context == null or context.caster == null:
		return false
	if not context.caster.has_method("get_component"):
		return false
	var ability_controller = context.caster.get_component(AbilityController)
	if ability_controller == null:
		return false
	return ability_controller.get_skill_level(hit_buff_required_skill_id) >= maxi(1, hit_buff_required_skill_level)


## 通知技能命中（触发 Ability.ability_hit 信号）
func _notify_ability_hit(target: Node) -> void:
	if context and context.ability:
		context.ability.ability_hit.emit(target, context)
