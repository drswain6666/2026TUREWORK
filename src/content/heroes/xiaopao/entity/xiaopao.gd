## 小炮 (Xiaopao)
##
## 占位英雄：资源由薇恩模板复制，技能独立配置。
class_name Xiaopao
extends Entity

@export var footstep_clip: AudioConfig

var xiaopao_stats: CharacterStats:
	get: return stats as CharacterStats


func _ready() -> void:
	should_cleanup_on_death = false
	add_to_group("character")
	super._ready()


func _setup_collision_identity() -> void:
	collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
	collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY
	])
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
	if not health_changed.is_connected(_on_health_changed_bus_sync):
		health_changed.connect(_on_health_changed_bus_sync)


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
	if ac:
		ac.trigger_ability(ability)


func _handle_upgrade_skill(target_entity: Node, skill_id: StringName) -> void:
	if target_entity != self:
		return
	try_upgrade_skill(skill_id)


func _handle_request_attribute_select(target_entity: Node) -> void:
	if target_entity != self:
		return
	AttributeProgressionRuntime.try_open_attribute_select(self)
