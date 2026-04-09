## 头像区：3 选 1 属性入口（与技能升级共用技能点）
## [attribute_entry_enabled] 为 false 时仅作「▲」条外观，由父节点（如 SpellButton）接管 pressed/显隐。
class_name AttributeUpgradeButton
extends Button

const _AttrProg = preload("res://src/framework/stats/attribute/attribute_progression_runtime.gd")

@export var attribute_entry_enabled: bool = true


func _ready() -> void:
	text = "▲"
	if not attribute_entry_enabled:
		process_mode = Node.PROCESS_MODE_INHERIT
		tooltip_text = ""
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	tooltip_text = "消耗1技能点：三选一属性"
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	if not ProgressionEventBus.skill_points_changed.is_connected(_on_skill_points_changed):
		ProgressionEventBus.skill_points_changed.connect(_on_skill_points_changed)
	if not ProgressionEventBus.level_up.is_connected(_on_level_up):
		ProgressionEventBus.level_up.connect(_on_level_up)
	if not CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.connect(_on_character_ready)
	if not ProgressionEventBus.progression_initialized.is_connected(_on_progression_initialized):
		ProgressionEventBus.progression_initialized.connect(_on_progression_initialized)
	call_deferred("_refresh_visibility")


func _exit_tree() -> void:
	if not attribute_entry_enabled:
		return
	if ProgressionEventBus.skill_points_changed.is_connected(_on_skill_points_changed):
		ProgressionEventBus.skill_points_changed.disconnect(_on_skill_points_changed)
	if ProgressionEventBus.level_up.is_connected(_on_level_up):
		ProgressionEventBus.level_up.disconnect(_on_level_up)
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	if ProgressionEventBus.progression_initialized.is_connected(_on_progression_initialized):
		ProgressionEventBus.progression_initialized.disconnect(_on_progression_initialized)


func _on_progression_initialized(entity: Node, _cl: int, _ml: int, _ce: int, _re: int) -> void:
	_refresh_for_entity(entity)


func _on_character_ready(_character: Node) -> void:
	_refresh_visibility()


func _on_skill_points_changed(entity: Node, _pts: int) -> void:
	_refresh_for_entity(entity)


func _on_level_up(entity: Node, _old_lv: int, _new_lv: int) -> void:
	_refresh_for_entity(entity)


func _refresh_for_entity(entity: Node) -> void:
	var ch: Node = get_tree().get_first_node_in_group("character")
	if ch != null and entity == ch:
		_refresh_visibility()


func _refresh_visibility() -> void:
	var character: Node = get_tree().get_first_node_in_group("character")
	if character == null or not (character is Entity):
		visible = false
		return
	var ent: Entity = character as Entity
	visible = _AttrProg.can_open_attribute_select(ent)


func _on_pressed() -> void:
	if not attribute_entry_enabled:
		return
	var character: Node = get_tree().get_first_node_in_group("character")
	if character is Entity:
		ProgressionEventBus.emit_request_attribute_select(character as Entity)
