## 技能控制器 (Ability Controller)
##
## 管理实体的所有技能，包括槽位配置、冷却计算和技能触发。
## [br][br]
## [b]槽位系统：[/b]
## [br]• 被动技能槽（自动激活）
## [br]• 4个主动技能槽（slot_1 ~ slot_4）
## [br]• 普攻槽（鼠标右键）
## [br][br]
## [b]键位配置：[/b]
## [br]通过 key_1 ~ key_4 配置每个槽位的快捷键，默认为 Q/W/E/R
class_name AbilityController
extends Node

const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const NO_TARGET_TYPE: int = AbilityTargetSearcher.TargetType.NONE

## 技能槽位枚举（中性编号，与键位解耦）
enum Slot {
	PASSIVE,  ## 被动技能槽
	SLOT_1,   ## 技能槽1
	SLOT_2,   ## 技能槽2
	SLOT_3,   ## 技能槽3
	SLOT_4,   ## 技能槽4（大招）
}

var abilities: Array[Ability] = []
var cooldowns: Dictionary = {}
var entity: Node = null

## 防抖：记录上次显示"目标超出范围"提示的时间
var _last_out_of_range_warning_time: int = 0
## 防抖时间间隔（毫秒）
var _warning_debounce_ms: int = 500

@export_group("键位配置")

## 技能槽1的快捷键
@export var key_1: String = "Q"

## 技能槽2的快捷键
@export var key_2: String = "W"

## 技能槽3的快捷键
@export var key_3: String = "E"

## 技能槽4的快捷键
@export var key_4: String = "R"

@export_group("技能槽位配置")

## 普攻技能（鼠标右键触发）
@export var basic_attack: Ability

## 被动技能（自动激活，不消耗不冷却）
@export var passive_ability: Ability

## 技能槽1
@export var slot_1: Ability

## 技能槽2
@export var slot_2: Ability

## 技能槽3
@export var slot_3: Ability

## 技能槽4（大招）
@export var slot_4: Ability


func _ready() -> void:
	entity = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)

	# 收集所有技能子节点（向后兼容）
	for child in get_children():
		if child is Ability:
			abilities.push_back(child)
	
	# 自动填充槽位（如果未手动配置）
	_auto_fill_slots()
	
	# 如果没有在 Inspector 中指定普攻，默认使用第一个技能
	if basic_attack == null and abilities.size() > 0:
		basic_attack = abilities[0]
	
	# MOBA 核心机制：同步感知范围与普攻范围
	_sync_sensor_range()
	
	# 延迟激活被动技能，确保 BuffComponent 已初始化
	# 使用 call_deferred 确保在 Entity._ready() 完成后再激活
	call_deferred("activate_passive")


## 自动填充槽位（从子节点顺序推断，向后兼容）
func _auto_fill_slots() -> void:
	var available: Array[Ability] = []
	for a in abilities:
		if a != basic_attack and a != passive_ability:
			available.append(a)
	
	# 按顺序填充未配置的槽位
	var idx := 0
	if not slot_1 and idx < available.size():
		slot_1 = available[idx]
		idx += 1
	if not slot_2 and idx < available.size():
		slot_2 = available[idx]
		idx += 1
	if not slot_3 and idx < available.size():
		slot_3 = available[idx]
		idx += 1
	if not slot_4 and idx < available.size():
		slot_4 = available[idx]


## 激活被动技能
## 在 _ready() 和 revive() 时调用
func activate_passive() -> void:
	if not passive_ability:
		return
	
	if not entity:
		return
	
	# 创建上下文并激活被动
	passive_ability.activate(entity)


## 获取指定槽位的技能
func get_ability_by_slot(slot: Slot) -> Ability:
	match slot:
		Slot.PASSIVE: return passive_ability
		Slot.SLOT_1: return slot_1
		Slot.SLOT_2: return slot_2
		Slot.SLOT_3: return slot_3
		Slot.SLOT_4: return slot_4
		_: return null


## 获取指定槽位的键位
func get_key_for_slot(slot: Slot) -> String:
	match slot:
		Slot.SLOT_1: return key_1
		Slot.SLOT_2: return key_2
		Slot.SLOT_3: return key_3
		Slot.SLOT_4: return key_4
		_: return ""


## 获取 UI 显示用的槽位数据
## 返回数组：[{slot: Slot, ability: Ability, key: String}, ...]
func get_ui_slot_data() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	
	# 被动技能槽（无键位）
	if passive_ability:
		result.append({
			"slot": Slot.PASSIVE,
			"ability": passive_ability,
			"key": ""
		})
	
	# 4个主动技能槽位
	var slots := [
		[Slot.SLOT_1, slot_1],
		[Slot.SLOT_2, slot_2],
		[Slot.SLOT_3, slot_3],
		[Slot.SLOT_4, slot_4],
	]
	
	for item in slots:
		var slot: Slot = item[0]
		var ability: Ability = item[1]
		if ability:
			result.append({
				"slot": slot,
				"ability": ability,
				"key": get_key_for_slot(slot),
				"skill_id": ability.stats.skill_id if ability.stats else &""
			})
	
	return result


## 按技能ID应用指定等级的数值资源（不改变原释放逻辑）
func apply_skill_level_stats(skill_id: StringName, growth_table: Resource, level: int) -> void:
	if skill_id.is_empty() or growth_table == null:
		return
	var skill_cfg = growth_table.get_skill_config(skill_id)
	if skill_cfg == null:
		return
	var stats_for_level: AbilityStats = skill_cfg.get_stats_for_level(level)
	if stats_for_level == null:
		return

	var duplicated_stats: AbilityStats = stats_for_level.duplicate(true)
	for ability in _get_all_abilities():
		if ability == null or ability.stats == null:
			continue
		if ability.stats.skill_id != skill_id:
			continue
		ability.stats = duplicated_stats.duplicate(true)


func _get_all_abilities() -> Array[Ability]:
	var list: Array[Ability] = []
	for ability in abilities:
		if ability:
			list.append(ability)
	for slot in [passive_ability, basic_attack, slot_1, slot_2, slot_3, slot_4]:
		var a: Ability = slot
		if a and not list.has(a):
			list.append(a)
	return list


## 获取用于在 UI（技能栏）中显示的技能列表（向后兼容）
## 排除标记为普攻的技能，因为它们通常绑定在鼠标按键上
func get_ui_abilities() -> Array[Ability]:
	var list: Array[Ability] = []
	for a in abilities:
		if a != basic_attack:
			list.append(a)
	return list


func _sync_sensor_range() -> void:
	if not entity: return
	var sensor = entity.get_component(SensorComponent)
	if not sensor:
		sensor = entity.create_sensor()
		# 如果传感器是动态创建的，需要重新设置 collision_mask
		if entity.has_method("_setup_collision_identity"):
			entity._setup_collision_identity()
		
	if sensor:
		var range_val = get_basic_attack_tracking_range()
		sensor.set_radius(range_val)


func get_basic_attack_range() -> float:
	return get_ability_range(basic_attack)


func get_basic_attack_tracking_range() -> float:
	if basic_attack and basic_attack.stats:
		return basic_attack.stats.tracking_range
	return 300.0


## 获取普攻当前的首选目标
func get_basic_attack_target() -> Node:
	var targets = get_ability_targets(basic_attack)
	if targets.size() > 0 and (targets[0] is CharacterBody2D):
		return targets[0] as Node
	return null


## 获取指定技能的范围
func get_ability_range(ability: Ability) -> float:
	if not ability: return 100.0
	
	# 优先级：1. 技能节点下的 AbilityRange 组件
	var range_comp = ability.get_range_component()
	if range_comp:
		return range_comp.get_range()
	
	# 优先级：2. 技能绑定的 Stats 资源
	if ability.stats:
		return ability.stats.ability_range
		
	return 100.0


## 获取指定技能当前可用的目标（由技能自己的搜索组件决定）
func get_ability_targets(ability: Ability) -> Array:
	if not ability: return []
	
	var searcher = ability.get_target_searcher()
	if searcher:
		# 创建一个临时的 context 进行搜索测试
		var context = AbilityContext.new(entity, ability)
		return searcher.search_targets(context)
	
	# 如果技能没配搜索器，默认使用实体的通用传感器寻找最近敌人
	var sensor := entity.get_component(SensorComponent) as SensorComponent
	if sensor:
		var t = sensor.get_nearest_enemy()
		return [t] if t else []
		
	return []


func _process(delta: float) -> void:
	for ability in cooldowns.keys():
		if cooldowns[ability] > 0.0:
			cooldowns[ability] = max(cooldowns[ability] - delta, 0.0)
			ability.current_cooldown = cooldowns[ability]
 

func trigger_ability_by_idx(idx: int) -> void:
	if idx < 0 or idx >= abilities.size():
		push_warning("[AbilityController] Ability index %d out of range!" % idx)
		return

	var ability = abilities[idx]
	trigger_ability(ability)


## 通过槽位触发技能
func trigger_ability_by_slot(slot: Slot) -> void:
	var ability = get_ability_by_slot(slot)
	if ability:
		trigger_ability(ability)


func trigger_ability(ability: Ability) -> void:
	if ability == null:
		push_warning("[AbilityController] Ability is null!")
		return

	# 被动技能不能手动触发
	if ability.stats and ability.stats.is_passive:
		return

	# 健壮性检查：使用字典 get 方法并提供默认值 0.0，避免空值导致比较报错
	if cooldowns.get(ability, 0.0) > 0.0:
		return
	
	# 检查技能是否正在施放中
	if ability.is_casting:
		return

	# 统一的目标检查：检查技能是否需要目标
	var searcher = ability.get_target_searcher()
	if searcher and searcher.requires_target:
		# 创建临时 context 用于检查
		var context = AbilityContext.new(entity, ability)
		# 先检查是否有目标但超出范围
		if searcher.has_target_out_of_range(context):
			_show_target_out_of_range_message()
			return
		# 再检查是否有有效目标
		var targets = get_ability_targets(ability)
		if targets.is_empty():
			# 没有目标，显示飘字提示，不进入CD
			_show_no_target_message(searcher.target_type)
			return

	if not _try_consume_energy_for_ability(ability):
		_show_energy_not_enough_message()
		return

	ability.activate(entity)
	
	# 延迟冷却时间：等待技能结束信号
	# 如果技能有持续时间（如Buff持续时间、Manifest持续时间），会在持续时间结束后发出 ability_finished 信号
	# 如果没有持续时间，立即设置冷却时间
	_set_cooldown_on_finish(ability)


func _try_consume_energy_for_ability(ability: Ability) -> bool:
	if not entity or not ability:
		return true

	if not entity.has_method("get_component"):
		return true

	var energy_comp = entity.get_component(EnergyComponentScript)
	if not energy_comp:
		return true

	# 右键普攻保持与旧版本一致：不走能量扣除，避免影响基础移动/攻击手感。
	if ability == basic_attack:
		energy_comp.set_reference_cost(0.0)
		return true

	var energy_cost: float = 0.0
	if ability.stats:
		energy_cost = float(ability.stats.energy_cost)

	energy_comp.set_reference_cost(energy_cost)
	return energy_comp.try_consume(energy_cost)


## 设置冷却时间（延迟到技能结束）
## [br]检查技能是否有需要等待的组件，如果有则等待 ability_finished 信号，否则立即设置冷却时间
func _set_cooldown_on_finish(ability: Ability) -> void:
	if not ability:
		return
	
	# 检查技能是否有需要等待的组件
	var has_duration_component = false
	
	# 检查是否有 AbilityApplyBuff（Buff持续时间）
	for child in ability.get_children():
		if child is AbilityApplyBuff:
			var apply_buff = child as AbilityApplyBuff
			if apply_buff.notify_ability_finish_on_buff_removed:
				has_duration_component = true
				break
	
	# 检查是否有 AbilitySpawnManifest with use_toggle_control（Manifest持续时间）
	if not has_duration_component:
		for child in ability.get_children():
			if child is AbilitySpawnManifest:
				var spawn_manifest = child as AbilitySpawnManifest
				if spawn_manifest.use_toggle_control:
					has_duration_component = true
					break
	
	if has_duration_component:
		# 有持续时间组件，等待技能结束信号
		if not ability.ability_finished.is_connected(_on_ability_finished.bind(ability)):
			ability.ability_finished.connect(_on_ability_finished.bind(ability), CONNECT_ONE_SHOT)
	else:
		# 没有持续时间组件，立即设置冷却时间并清除施放状态
		ability.is_casting = false
		_apply_cooldown(ability)


## 技能结束回调：设置冷却时间
func _on_ability_finished(ability: Ability) -> void:
	# is_casting 已在 ability.finish() 中清除
	_apply_cooldown(ability)


## 应用冷却时间
func _apply_cooldown(ability: Ability) -> void:
	if not ability:
		return
	
	# 数据驱动：强制从 AbilityStats 获取冷却时间，缺失则报错或使用 fallback
	var cd: float = 1.0
	if ability.stats:
		cd = ability.stats.cooldown
	else:
		push_error("[%s] Ability %s has no AbilityStats resource!" % [entity.name, ability.name])
	
	cooldowns[ability] = cd


## 检查技能是否是单位目标技能
## [br]判断标准：有 AbilityTargetSearcher 组件且 requires_target = true
## [br][b]注意：[/b]此方法已废弃，保留以兼容旧代码。新代码应直接检查 searcher.requires_target
func _is_target_unit_ability(ability: Ability) -> bool:
	if not ability:
		return false
	
	var searcher = ability.get_target_searcher()
	if searcher:
		return searcher.requires_target
	
	return false


## 显示"没有目标"的飘字提示
## [br]根据目标类型显示不同的提示信息
## [br][br]
## @param target_type 目标类型（AbilityTargetSearcher.TargetType）
func _show_no_target_message(target_type: int = NO_TARGET_TYPE) -> void:
	if not entity or not (entity is Node2D):
		return
	
	var entity_pos = (entity as Node2D).global_position
	var message: String = ""
	
	# 根据目标类型显示不同的提示
	match target_type:
		AbilityTargetSearcher.TargetType.UNIT_TARGET:
			message = "需要选中敌人"
		AbilityTargetSearcher.TargetType.AUTO_NEAREST:
			message = "周围没有目标"
		AbilityTargetSearcher.TargetType.GROUND_TARGET:
			message = "请选择目标位置"
		AbilityTargetSearcher.TargetType.DIRECTION:
			message = "请选择方向"
		_:
			message = "无法施放"
	
	FloatText.show(message, entity_pos, Color.YELLOW)


## 显示"目标超出范围"的飘字提示
func _show_target_out_of_range_message() -> void:
	# 防抖检查：短时间内只提示1次
	var current_time = Time.get_ticks_msec()
	if current_time - _last_out_of_range_warning_time < _warning_debounce_ms:
		return  # 防抖期内，忽略
	
	_last_out_of_range_warning_time = current_time
	
	if not entity or not (entity is Node2D):
		return
	
	var entity_pos = (entity as Node2D).global_position
	FloatText.show("目标超出范围", entity_pos, Color.ORANGE)


func _show_energy_not_enough_message() -> void:
	if not entity or not (entity is Node2D):
		return

	var entity_pos = (entity as Node2D).global_position
	FloatText.show("能量不足", entity_pos, Color.CORAL)
