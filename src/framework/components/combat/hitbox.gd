## 伤害盒组件 (Hitbox)
##
## 定义伤害范围及属性，负责与其重叠的 [Hurtbox] 进行伤害结算。
## [br]自动根据阵营设置碰撞层，实现敌我识别。
class_name Hitbox
extends Area2D

## 命中受击盒时触发
signal hit_hurtbox(hurtbox: Hurtbox)

## 伤害数值（静态策略使用）
## [br]如果 damage_strategy 存在且为动态策略，此值可能为占位值或0
@export var damage_amount: float = 10.0

## 伤害计算策略（动态策略使用）
## [br]如果存在且 requires_target() 返回 true，则在命中时动态计算伤害
var damage_strategy: DamageCalculationStrategy = null

## 击退力度
@export var knockback_force: float = 0.0

## 打击表现资源（震动、闪白、粒子等）。留空时使用系统默认 [code]standard_hit.tres[/code]
@export var hit_effect_data: HitEffectData

## 未配置打击效果时使用的默认资源路径（普攻/小怪受击反馈）
const DEFAULT_HIT_EFFECT_PATH := "res://resources/system/hit_effects/standard_hit.tres"

## 为 true 且未配置 hit_effect_data 时，不加载 standard_hit；击退仅由 [member knockback_force] 等玩法侧决定
var suppress_default_hit_effect: bool = false
## 为 true 时击退方向为 (受击点 - knockback_direction_origin) 世界坐标
var use_knockback_direction_origin: bool = false
var knockback_direction_origin: Vector2 = Vector2.ZERO

## 非空时：仅对该实体（须与 [member Hurtbox.entity] 为同一节点）结算伤害与击退并触发 [signal hit_hurtbox]；
## 其余受击盒重叠则忽略（直线弹可穿透直至命中技能锁定的主目标）。
var damage_deal_entity: Node = null
## 非空时写入 [member DamageData.source_skill_id]；用于无 [AbilityManifest] 父链的瞬时 Hitbox（如程序化爆炸）。
var damage_source_skill_id: StringName = &""
## 脉冲爆炸挂在世界层时父链上无施法者 [Entity]，由此注入，供伤害计算与 [member DamageData.source_node]。
var logical_damage_caster: Entity = null

## 非空时：成功结算命中后向该技能发出 [signal Ability.ability_hit]（与 [ProjectileManifest] 行为对齐，供 [AbilityOnHitApplyBuff] 等使用）。
var logical_source_ability: Ability = null

## 为 false 时不连接 [signal Area2D.area_entered]，仅由 [method apply_overlapping_hurtboxes_now] 结算（瞬时爆炸/脉冲 AOE，避免与手动扫重叠双通道重复出伤）。须在入树 [method Node._ready] 前由 [HitboxSpawner] 写入。
var use_area_entered_for_hits: bool = true

## 阵营标识（更改时会自动同步物理层掩码）

@export_enum("Character", "Enemy", "Neutral") var team: String = "Neutral":
	set(value):
		team = value
		if is_inside_tree():
			_update_collision_masks()

func _ready() -> void:
	# 自动设置监控属性（若在信号/物理回调链路中 add_child，同步赋值会报错：
	# "Function blocked during in/out signal"，故延迟到帧末）
	set_deferred("monitoring", true)
	set_deferred("monitorable", false) # 攻击盒不需要被别人监控，它去监控别人
	
	_update_collision_masks()

	if use_area_entered_for_hits:
		area_entered.connect(_on_area_entered)

## 根据阵营更新物理层掩码
func _update_collision_masks() -> void:
	# 统一物理层：自身在第 5 格(16)
	collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_HITBOX)
	
	# 物理掩码：根据阵营盯着对方看
	if team == "Character":
		collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_ENEMY)
	elif team == "Enemy":
		collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
	else:
		# 中立阵营或者未定义，可能两边都看
		collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER) | CollisionConfig.layer(CollisionConfig.LAYER_ENEMY)

## 对当前已重叠的 [Hurtbox] 立即结算。与 [member use_area_entered_for_hits] 为 false 的脉冲盒配合，作为唯一出伤入口。
func apply_overlapping_hurtboxes_now() -> void:
	for area in get_overlapping_areas():
		if area is Hurtbox:
			_deliver_hit_to_hurtbox(area as Hurtbox)


func _on_area_entered(area: Area2D) -> void:
	if area is Hurtbox:
		_deliver_hit_to_hurtbox(area as Hurtbox)


func _deliver_hit_to_hurtbox(hurtbox: Hurtbox) -> void:
	# 1. 简单的阵营检查
	if hurtbox.team == self.team:
		return

	if damage_deal_entity != null and hurtbox.entity != damage_deal_entity:
		return

	# 打击效果：Hitbox 配置 > 同级 HitEffectComponent > 系统默认（standard_hit）
	var effect_data = hit_effect_data
	if not effect_data:
		var effect_comp = get_node_or_null("../HitEffectComponent")
		if effect_comp and "hit_effect_data" in effect_comp:
			effect_data = effect_comp.hit_effect_data
	if not effect_data and not suppress_default_hit_effect:
		effect_data = _get_default_hit_effect()

	# 2. 查找施法者实体（用于伤害计算和 source_node）
	var caster: Entity = logical_damage_caster

	# 优先从 AbilityManifest.context 获取施法者（最可靠）
	var manifest: AbilityManifest = null
	var node = get_parent()
	while node and not (node is AbilityManifest):
		node = node.get_parent()
	manifest = node as AbilityManifest

	if caster == null and manifest and manifest.context and manifest.context.caster:
		var caster_node = manifest.context.caster
		if caster_node is Entity:
			caster = caster_node as Entity

	# Fallback: 向上查找 Entity（兼容直接挂载在 Entity 下的情况）
	if not caster:
		# 优先检查父节点是否是 Entity（HitboxSpawner 直接添加到 Entity 下的情况）
		if get_parent() is Entity:
			caster = get_parent() as Entity
		else:
			# 否则向上查找 Entity
			var parent_node = get_parent()
			while parent_node and not (parent_node is Entity):
				parent_node = parent_node.get_parent()
			caster = parent_node as Entity

	# 3. 计算伤害值
	var final_damage: float = damage_amount
	var damage_type: DamageType.Type = DamageType.Type.PHYSICAL

	# 如果存在动态策略，使用动态计算
	if damage_strategy and damage_strategy.requires_target():
		var target: Entity = hurtbox.entity as Entity

		if caster and target:
			final_damage = damage_strategy.calculate_damage(caster, target)
			damage_type = damage_strategy.damage_type
		else:
			# 如果找不到 caster，使用静态伤害值（fallback）
			push_warning("[Hitbox] 动态策略需要 caster，但未找到，使用静态伤害值")

	# 4. 构造战斗载荷数据（击退仅来自 Hitbox，与 HitEffectData 解耦）
	var damage_data = DamageData.new()
	damage_data.amount = final_damage
	damage_data.damage_type = damage_type
	# 优先使用 caster Entity（避免三元两侧 Node 子类型推断不一致）
	if caster:
		damage_data.source_node = caster
	else:
		damage_data.source_node = owner
	damage_data.knockback_force = knockback_force
	damage_data.hit_effect = effect_data # 注入打击反馈数据
	if not damage_source_skill_id.is_empty():
		damage_data.source_skill_id = damage_source_skill_id
	elif manifest and manifest.context and manifest.context.ability and manifest.context.ability.stats:
		damage_data.source_skill_id = manifest.context.ability.stats.skill_id

	var kb_origin: Vector2
	if use_knockback_direction_origin:
		kb_origin = knockback_direction_origin
	else:
		kb_origin = global_position
		if caster and caster is Entity:
			kb_origin = caster.get_physics_position()
		elif caster:
			kb_origin = caster.global_position
		elif owner is Entity:
			kb_origin = owner.get_physics_position()
		elif owner is Node2D:
			kb_origin = owner.global_position

	var target_pos: Vector2
	if hurtbox.entity and hurtbox.entity is Entity:
		target_pos = hurtbox.entity.get_physics_position()
	else:
		target_pos = hurtbox.global_position
	damage_data.direction = (target_pos - kb_origin).normalized()

	# 5. "握手"：把数据交给受击盒
	hurtbox.handle_hit(damage_data)

	hit_hurtbox.emit(hurtbox)

	# 6. 通知施法者攻击命中（用于消耗型Buff等机制）
	if caster:
		_notify_attack_landed(caster, hurtbox.entity)

	_notify_ability_hit_if_any(hurtbox)


func _notify_ability_hit_if_any(hurtbox: Hurtbox) -> void:
	var ab: Ability = logical_source_ability
	if ab == null or not is_instance_valid(ab):
		return
	var ctx: AbilityContext = ab.get_cast_context()
	if ctx == null:
		return
	var victim: Node = hurtbox.entity
	if victim == null or not is_instance_valid(victim):
		return
	ab.ability_hit.emit(victim, ctx)


## 未配置时加载系统默认受击效果（避免每个技能/敌人都拖 standard_hit）
func _get_default_hit_effect() -> HitEffectData:
	if not ResourceLoader.exists(DEFAULT_HIT_EFFECT_PATH):
		return null
	return load(DEFAULT_HIT_EFFECT_PATH) as HitEffectData


## 通知施法者攻击命中
## @param caster_entity: 施法者实体（已在 _on_area_entered 中找到）
## @param target: 被命中的目标
func _notify_attack_landed(caster_entity: Entity, target: Node) -> void:
	if caster_entity and caster_entity.has_signal("attack_landed"):
		caster_entity.attack_landed.emit(target)