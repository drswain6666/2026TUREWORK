## 持续AOE伤害组件 (Ability AOE Damage)
##
## 在激活后持续一段时间，周期性对施法者周围敌人造成伤害。
## [br]适用于盖伦E（审判）、死亡之舞等持续性AOE技能。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置伤害间隔、持续时间、AOE半径
## [br]• 自动检测范围内敌人并造成伤害
## [br]• 支持击退效果
## [br]• 施法者死亡时自动停止
## [br][br]
## [b]工作流程：[/b]
## [codeblock]
## 1. 技能激活，开始持续效果
## 2. 立即造成第一次伤害
## 3. 每隔 tick_interval 秒造成一次伤害
## 4. duration 秒后自动结束
## [/codeblock]
## [br]
## [b]配置示例（盖伦E）：[/b]
## [codeblock]
## damage_per_tick: 15.0    # 每次15点伤害
## tick_interval: 0.5       # 每0.5秒一次
## duration: 3.0            # 持续3秒
## aoe_radius: 60.0         # 60像素半径
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityAOEDamage
extends AbilityComponent

## 每次伤害的数值
@export var damage_per_tick: float = 15.0

## 伤害间隔（秒）。
## [br]数值越小伤害频率越高。
@export var tick_interval: float = 0.5

## 持续时间（秒）。
## [br]效果会在此时间后自动结束。
@export var duration: float = 3.0

## AOE半径（像素）。
## [br]以施法者为中心的圆形检测范围。
@export var aoe_radius: float = 60.0

## 击退力度。
## [br]每次伤害附带的击退效果，0表示无击退。
@export var knockback_force: float = 0.0

## 内部计时器
var _tick_timer: float = 0.0
var _duration_timer: float = 0.0
var _is_active: bool = false
var _context: AbilityContext
var _caster: Entity

## 缓存的碰撞形状（避免每次 tick 重新创建）
var _cached_shape: CircleShape2D


func _activate(context: AbilityContext) -> void:
	_context = context
	_caster = context.caster as Entity
	if not _caster:
		push_warning("[AbilityAOEDamage] 施法者不是 Entity")
		return
	
	# 从 AbilityStats.parameters 读取参数（优先），否则使用 @export 默认值
	_load_parameters_from_stats(context)
	
	_is_active = true
	_tick_timer = 0.0
	_duration_timer = 0.0
	
	# 初始化缓存的碰撞形状
	if not _cached_shape:
		_cached_shape = CircleShape2D.new()
	_cached_shape.radius = aoe_radius
	
	# 监听施法者死亡信号
	if _caster.has_signal("died") and not _caster.died.is_connected(_on_caster_died):
		_caster.died.connect(_on_caster_died, CONNECT_ONE_SHOT)
	
	# 立即造成第一次伤害
	_deal_aoe_damage()
	
	# 启用 _process
	set_process(true)


## 施法者死亡时停止效果
func _on_caster_died(_entity: Node) -> void:
	_is_active = false
	set_process(false)


func _ready() -> void:
	set_process(false)


## 从 AbilityStats.parameters 加载参数
## 优先使用 Stats 中的配置，否则使用 @export 默认值
func _load_parameters_from_stats(context: AbilityContext) -> void:
	if not context.ability or not context.ability.stats:
		return
	
	var params := context.ability.stats.parameters
	if params.is_empty():
		return
	
	# 数据驱动：优先从配置读取
	damage_per_tick = params.get("damage_per_tick", params.get("damage", damage_per_tick))
	tick_interval = params.get("tick_interval", params.get("interval", tick_interval))
	duration = params.get("duration", duration)
	aoe_radius = params.get("aoe_radius", params.get("radius", aoe_radius))
	knockback_force = params.get("knockback_force", params.get("knockback", knockback_force))


func _process(delta: float) -> void:
	if not _is_active:
		set_process(false)
		return
	
	# 更新持续时间计时器
	_duration_timer += delta
	if _duration_timer >= duration:
		_is_active = false
		set_process(false)
		return
	
	# 更新伤害间隔计时器
	_tick_timer += delta
	while _tick_timer >= tick_interval:
		_tick_timer -= tick_interval
		_deal_aoe_damage()


## 造成AOE伤害
func _deal_aoe_damage() -> void:
	if not _caster or not is_instance_valid(_caster):
		_is_active = false
		return
	
	# 获取施法者阵营
	var caster_hurtbox := _caster.get_component(Hurtbox) as Hurtbox
	var caster_team := "Player"
	if caster_hurtbox:
		caster_team = caster_hurtbox.team
	
	# 在施法者位置检测范围内的敌人
	var space_state := _caster.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	
	# 使用缓存的圆形检测区域
	query.shape = _cached_shape
	query.transform = Transform2D(0, _caster.global_position)
	
	# 设置检测层 - 检测敌方 Hurtbox
	if caster_team == "Player":
		query.collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_ENEMY)
	else:
		query.collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_PLAYER)
	
	# 执行检测
	var results := space_state.intersect_shape(query, 32)
	
	# 对每个检测到的目标造成伤害
	for result in results:
		var collider = result.collider
		if not collider:
			continue
		
		# 尝试找到实体
		var target_entity: Entity = null
		if collider is Entity:
			target_entity = collider
		elif collider.has_method("get_parent"):
			var parent = collider.get_parent()
			while parent and not (parent is Entity):
				parent = parent.get_parent()
			if parent is Entity:
				target_entity = parent
		
		if not target_entity or target_entity == _caster:
			continue
		
		# 跳过同阵营
		var target_hurtbox := target_entity.get_component(Hurtbox) as Hurtbox
		if target_hurtbox and target_hurtbox.team == caster_team:
			continue
		
		# 造成伤害
		if target_entity.has_method("apply_damage"):
			var damage_data := DamageData.new()
			damage_data.amount = damage_per_tick
			damage_data.direction = (target_entity.global_position - _caster.global_position).normalized()
			damage_data.knockback_force = knockback_force
			target_entity.apply_damage(damage_per_tick, damage_data)
