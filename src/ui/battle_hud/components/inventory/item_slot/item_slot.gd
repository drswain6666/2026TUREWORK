## 背包单格 UI：与技能槽同款的底板框、图标、右下数量、左侧快捷键徽标、冷却遮罩（与 SpellButton 同向的径向 wipe）
class_name InventoryItemSlot
extends TextureButton

const ItemCatalogScript = preload("res://src/core/item_catalog.gd")

@export var slot_index: int = 0

@export var icon_rect: TextureRect
@export var stack_label: Label
@export var cooldown_bar: TextureProgressBar
@export var cooldown_label: Label
## 快捷键编号 Label（无底图，左下角，outline 保证可读性）
@export var hotkey_badge: Label
@export var drop_highlight: ColorRect

## 空槽轮廓；拖拽悬停时用更亮同色
const DROP_PREVIEW_COLOR: Color = Color(0.85, 0.92, 1, 0.38)
const EMPTY_FRAME_COLOR: Color = Color(0.85, 0.92, 1, 0.16)

var _drop_preview_active: bool = false
var _slot_empty: bool = true


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if drop_highlight:
		drop_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sync_drop_highlight_visual()
	if cooldown_bar:
		cooldown_bar.visible = false
	if stack_label:
		stack_label.visible = false
	if hotkey_badge:
		hotkey_badge.visible = false


func set_drop_preview_active(active: bool) -> void:
	_drop_preview_active = active
	_sync_drop_highlight_visual()


func _sync_drop_highlight_visual() -> void:
	if not drop_highlight:
		return
	if _drop_preview_active:
		drop_highlight.visible = true
		drop_highlight.color = DROP_PREVIEW_COLOR
	elif _slot_empty:
		drop_highlight.visible = true
		drop_highlight.color = EMPTY_FRAME_COLOR
	else:
		drop_highlight.visible = false


## [param hotkey_text] 战斗栏 1–6 的键位字符；扩展格传空。[br][param show_hotkey_badge] 仅当物品可被快捷键主动使用时为 true（如药水）。
func apply_slot_state(
		item_id: StringName,
		count: int,
		cooldown_remaining: float,
		cooldown_max: float,
		hotkey_text: String = "",
		show_hotkey_badge: bool = false,
	) -> void:
	var tex: Texture2D = null
	if not item_id.is_empty():
		var base: ItemData = ItemCatalogScript.get_item_data(item_id)
		if base:
			if base.icon:
				tex = base.icon
			elif base.icon_path != "":
				tex = load(base.icon_path) as Texture2D
	if icon_rect:
		icon_rect.texture = tex
		icon_rect.visible = tex != null
	if stack_label:
		if item_id.is_empty() or count <= 1:
			stack_label.visible = false
		else:
			stack_label.visible = true
			stack_label.text = str(count)
	var on_cd: bool = cooldown_max > 0.0 and cooldown_remaining > 0.0
	if cooldown_bar:
		if on_cd and cooldown_max > 0.001:
			cooldown_bar.visible = true
			cooldown_bar.max_value = cooldown_max
			cooldown_bar.value = cooldown_remaining
		else:
			cooldown_bar.visible = false
	if cooldown_label:
		if on_cd:
			cooldown_label.visible = true
			if cooldown_remaining >= 10.0:
				cooldown_label.text = str(ceili(cooldown_remaining))
			else:
				cooldown_label.text = "%.1f" % cooldown_remaining
		else:
			cooldown_label.visible = false
	var show_badge: bool = show_hotkey_badge and not hotkey_text.is_empty() and not item_id.is_empty()
	if hotkey_badge:
		hotkey_badge.visible = show_badge
		if show_badge:
			hotkey_badge.text = hotkey_text
	_slot_empty = item_id.is_empty()
	disabled = item_id.is_empty()
	_sync_drop_highlight_visual()
