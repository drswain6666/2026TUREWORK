## 3 选 1 属性全屏界面（暂停游戏）
class_name AttributeSelectUI
extends CanvasLayer

const OptionCardScene: PackedScene = preload("res://src/ui/attribute_select/attribute_option_card.tscn")
const _OPTION_SCRIPT: Script = preload("res://src/framework/stats/attribute/attribute_option.gd")
const _AttrProg = preload("res://src/framework/stats/attribute/attribute_progression_runtime.gd")

@export var dimmer: ColorRect
@export var card_container: HBoxContainer

var _pending_entity: Entity = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if not ProgressionEventBus.attribute_select_requested.is_connected(_on_attribute_select_requested):
		ProgressionEventBus.attribute_select_requested.connect(_on_attribute_select_requested)


func _exit_tree() -> void:
	if ProgressionEventBus.attribute_select_requested.is_connected(_on_attribute_select_requested):
		ProgressionEventBus.attribute_select_requested.disconnect(_on_attribute_select_requested)


func _on_attribute_select_requested(entity: Node, options: Array) -> void:
	if entity == null or not (entity is Entity):
		return
	_pending_entity = entity as Entity
	_clear_cards()
	for item in options:
		if item is RefCounted and (item as RefCounted).get_script() == _OPTION_SCRIPT:
			var card: Node = OptionCardScene.instantiate()
			card_container.add_child(card)
			if card.has_method("setup"):
				card.call("setup", item)
			if card.has_signal("option_chosen") and not card.option_chosen.is_connected(_on_option_chosen):
				card.option_chosen.connect(_on_option_chosen)
	if dimmer:
		dimmer.visible = true
	visible = true
	get_tree().paused = true


func _clear_cards() -> void:
	if card_container == null:
		return
	for c in card_container.get_children():
		c.queue_free()


func _on_option_chosen(option: Variant) -> void:
	if _pending_entity == null:
		_close()
		return
	if not (option is RefCounted and (option as RefCounted).get_script() == _OPTION_SCRIPT):
		push_warning("[AttributeSelectUI] 选项类型不匹配，未应用（请检查 AttributeOption 脚本是否一致）")
		return
	if not _AttrProg.apply_attribute_option(_pending_entity, option):
		push_warning("[AttributeSelectUI] apply_attribute_option 失败（技能点、AbilityController 或 StatContainer 异常），界面保持打开")
		return
	_close()


func _close() -> void:
	get_tree().paused = false
	_pending_entity = null
	_clear_cards()
	if dimmer:
		dimmer.visible = false
	visible = false
