## 薇恩 (Vayne)
##
## 暗夜猎手，远程射手英雄。
## [br]继承自 [Entity]，实现薇恩专属的技能和表现。
## [br][br]
## [b]技能：[/b]
## [br]• 被动 - 暗夜猎手：追击敌人时加速
## [br]• Q - 翻滚突袭：短距离翻滚并强化下次攻击
## [br]• W - 圣银弩箭：三环真实伤害
## [br]• E - 恶魔审判：击退并可能眩晕
## [br]• R - 终极时刻：强化所有技能
class_name Vayne
extends Entity

## 脚步声音效配置
@export var footstep_clip: AudioConfig

var vayne_stats: CharacterStats:
	get: return stats as CharacterStats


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
