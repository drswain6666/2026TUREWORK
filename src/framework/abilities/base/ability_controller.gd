class_name AbilityController
extends Node

var abilities: Array[Ability] = []
var cooldowns: Dictionary = {}
var entity: Node = null

## 当前实体的普攻 (Basic Attack)
@export var basic_attack: Ability

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	entity = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)

	for child in get_children():
		if child is Ability:
			abilities.push_back(child)
	
	# 如果没有在 Inspector 中指定普攻，默认使用第一个技能
	if basic_attack == null and abilities.size() > 0:
		basic_attack = abilities[0]
	
	# MOBA 核心机制：同步感知范围与普攻范围
	_sync_sensor_range()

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

## 获取用于在 UI（技能栏）中显示的技能列表
## 排除标记为普攻的技能，因为它们通常绑定在鼠标按键上
func get_ui_abilities() -> Array[Ability]:
	var list: Array[Ability] = []
	for a in abilities:
		if a != basic_attack:
			list.append(a)
	return list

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
	if entity.get_component(SensorComponent):
		var t = entity.get_component(SensorComponent).get_nearest_enemy()
		return [t] if t else []
		
	return []

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	for ability in cooldowns.keys():
		if cooldowns[ability] > 0.0:
			cooldowns[ability] = max(cooldowns[ability] - delta, 0.0)
			ability.current_cooldown = cooldowns[ability]
 

func trigger_ability_by_idx(idx: int):
	if idx < 0 or idx >= abilities.size():
		print("Ability index %d out of range!" % idx)
		return

	var ability = abilities[idx]
	trigger_ability(ability)

func trigger_ability(ability: Ability):
	if ability == null:
		print("Ability is null!")
		return

	# 健壮性检查：使用字典 get 方法并提供默认值 0.0，避免空值导致比较报错
	if cooldowns.get(ability, 0.0) > 0.0:
		return

	ability.activate(entity)
	
	# 数据驱动：强制从 AbilityStats 获取冷却时间，缺失则报错或使用 fallback
	var cd: float = 1.0
	if ability.stats:
		cd = ability.stats.cooldown
	else:
		push_error("[%s] Ability %s has no AbilityStats resource!" % [entity.name, ability.name])
		
	cooldowns[ability] = cd
