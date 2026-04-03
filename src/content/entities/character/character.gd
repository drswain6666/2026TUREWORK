## 角色基类 (Character Base)
##
## 通用角色实体，继承自 [Entity]。
## [br]提供角色共有的功能：输入处理、技能触发、生命值同步。
## [br][br]
## [b]子类：[/b]
## [br]• [Garen] - 盖伦
## [br]• [Vayne] - 薇恩
class_name Character
extends Entity

## 脚步声音效配置
@export var footstep_clip: AudioConfig

var character_stats: CharacterStats:
	get: return stats as CharacterStats

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# 英雄死亡后不执行自动销毁，以便后续实现复活逻辑
	should_cleanup_on_death = false
	# 需要在 super._ready 前入组，确保 Entity 在初始化后能正确发出 character_ready
	add_to_group("character")
	super._ready()

func _setup_collision_identity() -> void:
	# 英雄身份：第 2 格
	collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
	
	# 英雄需要被墙(1)阻挡，且被怪物(4)阻挡防止穿体
	collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY
	])
	
	# 英雄的传感器视力：看敌军(4)和交互物(6)
	var sensor = get_component(SensorComponent)
	if sensor:
		sensor.collision_mask = CollisionConfig.mask([
			CollisionConfig.LAYER_ENEMY,
			CollisionConfig.LAYER_INTERACTABLE
		])

	if not CombatEventBus.play_cast_ability.is_connected(_handle_ability):
		CombatEventBus.play_cast_ability.connect(_handle_ability)
	if not CombatEventBus.request_upgrade_skill.is_connected(_handle_upgrade_skill):
		CombatEventBus.request_upgrade_skill.connect(_handle_upgrade_skill)
	if not CombatEventBus.request_attribute_select.is_connected(_handle_request_attribute_select):
		CombatEventBus.request_attribute_select.connect(_handle_request_attribute_select)
	
	# 连接生命值变化到全局信号
	if not health_changed.is_connected(_on_health_changed_bus_sync):
		health_changed.connect(_on_health_changed_bus_sync)
	
	# 被动技能现在由 AbilityController 管理
	

func _on_health_changed_bus_sync(curr: float, m: float) -> void:
	CombatEventBus.emit_character_health_changed(curr, m)


func _exit_tree() -> void:
	if CombatEventBus.play_cast_ability.is_connected(_handle_ability):
		CombatEventBus.play_cast_ability.disconnect(_handle_ability)
	if CombatEventBus.request_upgrade_skill.is_connected(_handle_upgrade_skill):
		CombatEventBus.request_upgrade_skill.disconnect(_handle_upgrade_skill)
	if CombatEventBus.request_attribute_select.is_connected(_handle_request_attribute_select):
		CombatEventBus.request_attribute_select.disconnect(_handle_request_attribute_select)
	if health_changed.is_connected(_on_health_changed_bus_sync):
		health_changed.disconnect(_on_health_changed_bus_sync)

func _handle_ability(ability: Ability) -> void:
	var ac = get_component(AbilityController)
	if ac: ac.trigger_ability(ability)


func _handle_upgrade_skill(target_entity: Node, skill_id: StringName) -> void:
	if target_entity != self:
		return
	try_upgrade_skill(skill_id)


func _handle_request_attribute_select(target_entity: Node) -> void:
	if target_entity != self:
		return
	AttributeProgressionRuntime.try_open_attribute_select(self)
