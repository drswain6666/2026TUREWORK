## 物品悬停说明框（布局与技能 Tooltip 一致）
class_name ItemTooltipPanel
extends PanelContainer

const ItemCatalogScript = preload("res://src/core/item_catalog.gd")

const TOOLTIP_VERTICAL_GAP: float = 14.0
const TOOLTIP_SCREEN_PADDING: float = 16.0

@export var title_label: Label
@export var desc_label: Label
@export var meta_label: Label

var _tween: Tween = null


func _ready() -> void:
	top_level = true
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	visible = false
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


func show_for_item(item_id: StringName, anchor_global_rect: Rect2) -> void:
	if item_id.is_empty():
		hide_immediate()
		return
	var base: ItemData = ItemCatalogScript.get_item_data(item_id)
	if base == null:
		hide_immediate()
		return
	if title_label:
		var t: String = base.item_name.strip_edges()
		if t.is_empty():
			t = String(item_id)
		title_label.text = t
	if desc_label:
		var d: String = base.description.strip_edges()
		if d.is_empty():
			d = "暂无描述"
		desc_label.text = d
	if meta_label:
		meta_label.visible = false
		meta_label.text = ""
	_layout_near_anchor(anchor_global_rect)
	if _tween and _tween.is_valid():
		_tween.kill()
	visible = true
	modulate.a = 0.0
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(self, "modulate:a", 1.0, 0.1)


func hide_tooltip() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if not visible:
		return
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(self, "modulate:a", 0.0, 0.08)
	_tween.tween_callback(_on_hide_done)


func hide_immediate() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	visible = false
	modulate.a = 0.0


func _on_hide_done() -> void:
	if is_instance_valid(self):
		visible = false


func _layout_near_anchor(anchor_rect: Rect2) -> void:
	var preferred_size: Vector2 = custom_minimum_size
	if preferred_size == Vector2.ZERO:
		preferred_size = Vector2(360.0, 200.0)
	size = preferred_size
	var center_x: float = anchor_rect.position.x + anchor_rect.size.x * 0.5
	var target_global := Vector2(
		center_x - preferred_size.x * 0.5,
		anchor_rect.position.y - preferred_size.y - TOOLTIP_VERTICAL_GAP
	)
	var viewport_rect: Rect2 = get_viewport_rect()
	var min_x: float = TOOLTIP_SCREEN_PADDING
	var max_x: float = viewport_rect.size.x - preferred_size.x - TOOLTIP_SCREEN_PADDING
	target_global.x = clampf(target_global.x, min_x, max_x)
	if target_global.y < TOOLTIP_SCREEN_PADDING:
		target_global.y = anchor_rect.position.y + anchor_rect.size.y + TOOLTIP_VERTICAL_GAP
	global_position = target_global
