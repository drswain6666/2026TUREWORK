class_name AbilityController
extends Node

var abilities: Array[Ability] = []
var cooldowns: Dictionary = {}
var entity: Entity = null

## 当前实体的普攻 (Basic Attack)
@export var basic_attack: Ability

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	entity = get_parent() as Entity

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
	var sensor = entity.get_node_or_null("SensorComponent")
	if sensor and sensor.has_method("set_radius"):
		var range_val = get_basic_attack_range()
		# 感知范围严格等于普攻距离
		sensor.set_radius(range_val)

func get_basic_attack_range() -> float:
	if basic_attack and basic_attack.stats:
		# 统一取 radius 作为攻击距离和感知范围
		return basic_attack.stats.parameters.get("radius", 100.0)
	return 100.0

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
	
	# 数据驱动：优先从 AbilityStats 获取冷却时间
	var cd: float = ability.cooldown
	if ability.stats:
		cd = ability.stats.cooldown
		
	cooldowns[ability] = cd
