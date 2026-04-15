## 目标搜索器基类 (Ability Target Searcher)
##
## 技能目标搜索组件的抽象基类。
## [br]负责寻找符合条件的目标并填充到 [AbilityContext]。
## [br][br]
## [b]内置搜索器类型：[/b]
## [br]• [AbilityTargetNearest] - 玩家选中的敌人（左键点击或右键攻击目标）
## [br]• [AbilityTargetCursor] - 使用鼠标位置（点地板技能）
## [br]• [AbilityTargetCharacter] - 搜索角色（敌人AI技能）
## [br]• [AbilityTargetSelf] - 目标是自己（自身Buff技能）
## [br]• [AbilityTargetUnitUnderCursor] - 鼠标指向的敌人（点击敌人施放）
## [br][br]
## [b]工作流程：[/b]
## [codeblock]
## 1. _activate() 被调用
## 2. 调用 search_targets() 获取目标列表
## 3. 将结果填充到 context.targets
## 4. 自动同步施法者朝向到首个目标
## [/codeblock]
## [br]
## [b]创建自定义搜索器：[/b]
## [codeblock]
## class_name MyTargetSearcher extends AbilityTargetSearcher
## 
## func search_targets(context: AbilityContext) -> Array:
##     # 自定义搜索逻辑
##     return [找到的目标]
## [/codeblock]
## [br]
## [b]返回值类型：[/b]
## [br]可以返回 [Entity] 节点或 [Vector2] 位置。
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetSearcher
extends AbilityComponent

const VisionQueryScript = preload("res://src/content/scenes/play_scene/vision/vision_query.gd")

## 目标类型枚举
enum TargetType {
	SELF,              ## 目标是自己（如盖伦W、薇恩R）
	GROUND_TARGET,     ## 鼠标选中的区域（如石头人大招、兰博大招）
	DIRECTION,         ## 鼠标指向的方向（如EZ的Q、寒冰的W）
	UNIT_TARGET,       ## 鼠标指向的敌人（如剑圣Q）
	AUTO_NEAREST,      ## 自动选择最近敌人（如盖伦R、薇恩E）
	NONE               ## 不需要目标
}

## 目标类型
## [br]定义技能需要什么类型的目标
@export var target_type: TargetType = TargetType.NONE

## 是否需要目标才能施放
## [br]如果为 true，没有目标时会阻止施放并显示提示
@export var requires_target: bool = false

## 当前选中的实体（通过监听 entity_selected/entity_deselected 维护，用于技能目标选择）
var _current_selected_entity: Node = null


func _ready() -> void:
	if not CombatEventBus.entity_selected.is_connected(_on_entity_selected):
		CombatEventBus.entity_selected.connect(_on_entity_selected)
	if not CombatEventBus.entity_deselected.is_connected(_on_entity_deselected):
		CombatEventBus.entity_deselected.connect(_on_entity_deselected)


func _exit_tree() -> void:
	if CombatEventBus.entity_selected.is_connected(_on_entity_selected):
		CombatEventBus.entity_selected.disconnect(_on_entity_selected)
	if CombatEventBus.entity_deselected.is_connected(_on_entity_deselected):
		CombatEventBus.entity_deselected.disconnect(_on_entity_deselected)


func _on_entity_selected(entity: Node) -> void:
	_current_selected_entity = entity


func _on_entity_deselected() -> void:
	_current_selected_entity = null


## 搜索并返回符合条件的目标。
## [br]子类必须重写此方法实现具体搜索逻辑。
## [br][br]
## @param context 技能上下文
## @return 目标数组（Entity 或 Vector2）
func search_targets(_context: AbilityContext) -> Array:
	return []


## 目标验证方法
## [br]检查当前是否有有效目标（在范围内）
## [br][br]
## @param context 技能上下文
## @return 如果有有效目标返回 true，否则返回 false
func has_valid_target(context: AbilityContext) -> bool:
	var targets = search_targets(context)
	return targets.size() > 0


## 当 [member AbilityContext.targets] 已由外部预填（如敌人 AI [method EnemySkillSelector.build_enemy_auto_cast_context] / [method AbilityController.try_trigger_auto_skills]）时，
## 校验其中每个目标是否均在 [method _get_ability_range] 内；用于防止追击途中无视 [AbilityStats.ability_range] 反复空放技能。
func are_prefilled_targets_in_cast_range(context: AbilityContext) -> bool:
	if context == null or context.targets.is_empty():
		return false
	for t: Variant in context.targets:
		if not _is_target_in_range(t, context):
			return false
	return true


## 检查是否有目标但超出范围
## [br]用于区分"没有目标"和"目标超出范围"两种情况
## [br]注意：仅用于玩家侧「搜索目标」路径；敌人 AI 使用预填目标时由 [method AbilityController._validate_prefilled_targets_for_cast] + [method are_prefilled_targets_in_cast_range] 校验距离。
## [br][br]
## @param context 技能上下文
## @return 如果有目标但超出范围返回 true，否则返回 false
func has_target_out_of_range(context: AbilityContext) -> bool:
	if not context or not context.caster:
		return false
	
	# 敌人AI不进行范围检查（允许敌人"看到"目标以便追击）
	if not context.caster.is_in_group("character"):
		return false
	
	# 检查当前选中的敌人（仅玩家，由 entity_selected 维护）
	if _current_selected_entity:
		var selected = _current_selected_entity
		if is_instance_valid(selected) and selected.is_in_group("enemy") and selected != context.caster:
			if not _is_player_visible_enemy_target(context, selected):
				return false
			if not _is_target_in_range(selected, context):
				return true
	
	# 检查 CommandReceiver 的攻击目标（仅玩家）
	var target_entity: Node2D = _get_combat_state_target_entity(context)
	if target_entity and is_instance_valid(target_entity) and target_entity.is_in_group("enemy"):
		if not _is_player_visible_enemy_target(context, target_entity):
			return false
		if not _is_target_in_range(target_entity, context):
			return true
	
	# 检查鼠标位置的敌人（仅玩家）
	var mouse_pos = get_window().get_camera_2d().get_global_mouse_position()
	var space_state = context.caster.get_world_2d().direct_space_state
	if space_state:
		var query := PhysicsPointQueryParameters2D.new()
		query.position = mouse_pos
		query.collision_mask = CollisionConfig.get_enemy_target_mask()
		query.collide_with_areas = true
		
		var results: Array[Dictionary] = space_state.intersect_point(query)
		for res: Dictionary in results:
			var collider: Object = res.collider
			var entity: Node = NodeUtils.get_first_parent_of_type(collider, Entity)
			
			if entity and entity.is_in_group("enemy") and entity != context.caster:
				if not _is_player_visible_enemy_target(context, entity):
					continue
				if not _is_target_in_range(entity, context):
					return true
	
	return false


## 获取技能的攻击范围
## [br]优先从 AbilityRange 组件获取，其次从 AbilityStats 获取
## [br][br]
## @param context 技能上下文
## @return 技能的攻击范围，未配置时返回 999999.0（允许无限距离）
func _get_ability_range(context: AbilityContext) -> float:
	if not context or not context.ability:
		return 999999.0
	
	var ext: float = _get_basic_attack_range_extension_pixels(context)
	# 优先级1: AbilityRange 组件（已对普攻叠加射程点数）
	var range_comp = context.ability.get_range_component()
	if range_comp:
		var rv: float = range_comp.get_range()
		if rv > 0.0:
			return rv
	
	# 优先级2: AbilityStats（无 AbilityRange 子节点时）
	if context.ability.stats:
		if context.ability.stats.uses_hitbox_range_authority():
			var sp: HitboxSpawner = context.ability.find_first_hitbox_spawner_in_subtree()
			if sp:
				return sp.get_authoritative_reach_pixels() + ext
			push_warning(
				"AbilityTargetSearcher: skill_id=%s range_authority=hitbox 但未找到 HitboxSpawner，已回退 ability_range。"
				% String(context.ability.stats.skill_id)
			)
		var rv_stats: float = context.ability.stats.ability_range
		if rv_stats > 0.0:
			return rv_stats + ext
	
	# 默认值（如果技能没有配置范围，返回一个很大的值，允许施放）
	return 999999.0


func _get_basic_attack_range_extension_pixels(context: AbilityContext) -> float:
	if context == null or context.caster == null or context.ability == null:
		return 0.0
	if not context.caster is Entity:
		return 0.0
	var ac: AbilityController = context.caster.get_component(AbilityController) as AbilityController
	if ac == null or not ac.is_basic_attack_skill(context.ability):
		return 0.0
	return ac.get_basic_attack_range_extension_pixels()


## 检查目标是否在技能范围内
## [br][br]
## @param target 目标（可以是 Node2D 或 Vector2）
## @param context 技能上下文
## @return 如果目标在范围内返回 true，否则返回 false
func _is_target_in_range(target: Variant, context: AbilityContext) -> bool:
	if not context or not context.caster or not target:
		return false
	
	var target_pos: Vector2
	if target is Entity:
		target_pos = target.get_physics_position()
	elif target is Node2D:
		target_pos = target.global_position
	elif target is Vector2:
		target_pos = target
	else:
		return false
	
	var caster_pos: Vector2
	if context.caster is Entity:
		caster_pos = context.caster.get_physics_position()
	else:
		caster_pos = context.caster.global_position

	var ability: Ability = context.ability
	if (
		ability != null
		and ability.stats != null
		and ability.stats.uses_hitbox_range_authority()
		and context.caster is Entity
	):
		var sp: HitboxSpawner = ability.find_first_hitbox_spawner_in_subtree()
		if sp:
			var caster_ent: Entity = context.caster as Entity
			var to_target: Vector2 = target_pos - caster_pos
			if to_target.length_squared() <= 1e-6:
				return sp.is_world_point_in_melee_shape(caster_ent, target_pos)
			return sp.is_world_point_in_melee_shape_with_facing(
				caster_ent, target_pos, to_target.normalized()
			)

	var ability_range: float = _get_ability_range(context)
	var distance: float = caster_pos.distance_to(target_pos)
	return distance <= ability_range


## 根据 [param context.targets] 的首个目标，把施法者 [member Entity.facing_direction] 指向该目标。
## [br][b]必须调用场景：[/b][AbilityController] 已预填目标时会跳过 [method activate]，但仍需对齐朝向。
func apply_facing_to_primary_target(context: AbilityContext) -> void:
	if not context or not context.caster or context.targets.is_empty():
		return
	var first_target: Variant = context.targets[0]
	var target_pos: Vector2
	if first_target is Entity:
		target_pos = first_target.get_physics_position()
	elif first_target is Node2D:
		target_pos = first_target.global_position
	elif first_target is Vector2:
		target_pos = first_target
	else:
		return
	if target_pos == Vector2.ZERO:
		return
	var caster_pos: Vector2
	if context.caster is Entity:
		caster_pos = context.caster.get_physics_position()
	else:
		caster_pos = context.caster.global_position
	var dir: Vector2 = (target_pos - caster_pos).normalized()
	if dir.length() > 0.1:
		context.caster.facing_direction = dir


func _activate(context: AbilityContext) -> void:
	# 激活时自动搜索并填充 context
	var targets = search_targets(context)
	if targets.size() > 0:
		context.targets = targets
	apply_facing_to_primary_target(context)


func _get_combat_state_target_entity(context: AbilityContext) -> Node2D:
	if context == null or context.caster == null:
		return null
	if not context.caster.has_method("get_combat_actor_state"):
		return null
	var st: CombatActorState = context.caster.get_combat_actor_state() as CombatActorState
	if st == null or st.target_id == 0:
		return null
	var n: Node = CombatEntityRegistry.get_entity(st.target_id)
	return n as Node2D


func _is_player_visible_enemy_target(context: AbilityContext, target: Node) -> bool:
	if target == null:
		return false
	if context == null or context.caster == null:
		return true
	if not context.caster.is_in_group("character"):
		return true
	if not target.is_in_group("enemy"):
		return true
	return VisionQueryScript.is_entity_visible_for_player(self, target)
