## 3 选 1 属性全屏界面（暂停游戏）
class_name AttributeSelectUI
extends CanvasLayer

const OptionCardScene: PackedScene = preload("res://src/ui/attribute_select/attribute_option_card.tscn")
const OptionScript: Script = preload("res://src/framework/stats/attribute/attribute_option.gd")

@export var dimmer: ColorRect
@export var card_container: HBoxContainer

var _pending_entity: Entity = null
var _pending_option: Variant = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if not ProgressionEventBus.attribute_select_requested.is_connected(_on_attribute_select_requested):
		ProgressionEventBus.attribute_select_requested.connect(_on_attribute_select_requested)
	if not ProgressionEventBus.attribute_selected.is_connected(_on_attribute_selected):
		ProgressionEventBus.attribute_selected.connect(_on_attribute_selected)


func _exit_tree() -> void:
	if ProgressionEventBus.attribute_select_requested.is_connected(_on_attribute_select_requested):
		ProgressionEventBus.attribute_select_requested.disconnect(_on_attribute_select_requested)
	if ProgressionEventBus.attribute_selected.is_connected(_on_attribute_selected):
		ProgressionEventBus.attribute_selected.disconnect(_on_attribute_selected)


func _on_attribute_select_requested(entity: Node, options: Array) -> void:
	if entity == null or not (entity is Entity):
		return
	_pending_entity = entity as Entity
	_pending_option = null
	_clear_cards()
	for item in options:
		if item is RefCounted and (item as RefCounted).get_script() == OptionScript:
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
	if not (option is RefCounted and (option as RefCounted).get_script() == OptionScript):
		push_warning("[AttributeSelectUI] Invalid attribute option payload")
		return
	_pending_option = option
	ProgressionEventBus.emit_request_attribute_apply(_pending_entity, option)


func _on_attribute_selected(entity: Node, option: Variant) -> void:
	if _pending_entity == null:
		return
	if entity != _pending_entity:
		return
	if option != _pending_option:
		return
	_close()


func _close() -> void:
	get_tree().paused = false
	_pending_entity = null
	_pending_option = null
	_clear_cards()
	if dimmer:
		dimmer.visible = false
	visible = false
