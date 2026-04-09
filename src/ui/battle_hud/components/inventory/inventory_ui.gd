## 背包格子区域：可配置槽位区间（底栏 0–5 / 扩展窗口 6–11），支持跨 [peer] 拖拽与丢弃。
class_name InventoryUI
extends VBoxContainer

const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const GameDataScript = preload("res://src/core/runtime/game_data.gd")

const HOTBAR_ACTIONS: Array[StringName] = [
	KeybindManager.ITEM_SLOT_1, KeybindManager.ITEM_SLOT_2, KeybindManager.ITEM_SLOT_3,
	KeybindManager.ITEM_SLOT_4, KeybindManager.ITEM_SLOT_5, KeybindManager.ITEM_SLOT_6,
]
const ITEM_DATA_SCRIPT: Script = preload("res://src/framework/items/item_data.gd")
const CONSUMABLE_DATA_SCRIPT: Script = preload("res://src/framework/items/consumable_data.gd")

const BAG_BTN_TEXT_EXPAND: String = "展开背包"
const BAG_BTN_TEXT_CLOSE: String = "关闭背包"
const BAG_THEME_COLLAPSED: StringName = &"ButtonMedium"
const BAG_THEME_EXPANDED: StringName = &"ButtonAccent"

@export var drag_start_pixels: float = 6.0
## 本区域映射到 [InventoryRuntime] 的起始槽位（底栏 0，背包窗 6）
@export var slot_index_base: int = 0
## 格子数量（通常为 6）
@export var slot_count: int = 6

@export var slot_grid: GridContainer
@export var bag_button: Button
@export var drag_ghost: TextureRect
@export var item_tooltip: PanelContainer
## 与底栏配对的扩展背包窗口（仅底栏脚本赋值；点击 [bag_button] 切换显隐）
@export var bag_window: InventoryBagWindow
## 另一块格子 UI，用于跨区域命中与丢弃范围合并
@export var peer: InventoryUI

var _slots: Array[TextureButton] = []
var _hover_slot_for_tooltip: int = -1
var _pending_drag_slot: int = -1
var _drag_start_global: Vector2 = Vector2.ZERO
var _drag_active: bool = false
var _drag_from_slot: int = -1
var _tooltip_item_id: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collect_slots()
	if bag_button and not bag_button.pressed.is_connected(_on_bag_button_pressed):
		bag_button.pressed.connect(_on_bag_button_pressed)
	_try_connect_bag_window_signals()
	if drag_ghost:
		drag_ghost.top_level = true
		drag_ghost.visible = false
		drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drag_ghost.z_index = 100
	if item_tooltip:
		item_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not InventoryEventBus.player_inventory_changed.is_connected(_on_inventory_changed):
		InventoryEventBus.player_inventory_changed.connect(_on_inventory_changed)
	if not InventoryEventBus.player_inventory_cooldown_tick.is_connected(_on_inventory_cooldown_tick):
		InventoryEventBus.player_inventory_cooldown_tick.connect(_on_inventory_cooldown_tick)
	for s: TextureButton in _slots:
		var si: int = int(s.get("slot_index"))
		if not s.gui_input.is_connected(_on_slot_gui_input):
			s.gui_input.connect(_on_slot_gui_input.bind(si))
		if not s.mouse_entered.is_connected(_on_slot_mouse_entered):
			s.mouse_entered.connect(_on_slot_mouse_entered.bind(si))
		if not s.mouse_exited.is_connected(_on_slot_mouse_exited):
			s.mouse_exited.connect(_on_slot_mouse_exited)
	_refresh_all_slots()
	_update_bag_button_visual()
	set_process(false)


func _exit_tree() -> void:
	if InventoryEventBus.player_inventory_changed.is_connected(_on_inventory_changed):
		InventoryEventBus.player_inventory_changed.disconnect(_on_inventory_changed)
	if InventoryEventBus.player_inventory_cooldown_tick.is_connected(_on_inventory_cooldown_tick):
		InventoryEventBus.player_inventory_cooldown_tick.disconnect(_on_inventory_cooldown_tick)


func _input(event: InputEvent) -> void:
	if _drag_active:
		return
	if _pending_drag_slot >= 0:
		if event is InputEventMouseMotion:
			var motion := event as InputEventMouseMotion
			if motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
				if motion.global_position.distance_to(_drag_start_global) > drag_start_pixels:
					_begin_drag(_pending_drag_slot)
		elif event is InputEventMouseButton:
			var mb2 := event as InputEventMouseButton
			if mb2.button_index == MOUSE_BUTTON_LEFT and not mb2.pressed:
				if mb2.global_position.distance_to(_drag_start_global) <= drag_start_pixels:
					InventoryEventBus.emit_player_item_use_requested(_pending_drag_slot)
				_pending_drag_slot = -1


func _unhandled_input(event: InputEvent) -> void:
	if _drag_active:
		return
	if slot_index_base != 0:
		return
	for i: int in range(mini(HOTBAR_ACTIONS.size(), InventoryRuntimeScript.get_hotbar_size())):
		if event.is_action_pressed(HOTBAR_ACTIONS[i]):
			InventoryEventBus.emit_player_item_use_requested(i)
			get_viewport().set_input_as_handled()
			return


func _process(_delta: float) -> void:
	if _drag_active:
		_update_drop_highlights()
		if drag_ghost and drag_ghost.visible:
			drag_ghost.global_position = get_global_mouse_position() - drag_ghost.size * 0.5
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_finish_drag(get_global_mouse_position())


func bind_bag_window(window: InventoryBagWindow) -> void:
	bag_window = window
	_try_connect_bag_window_signals()
	_update_bag_button_visual()


func _try_connect_bag_window_signals() -> void:
	if bag_window and not bag_window.visibility_changed.is_connected(_on_bag_window_visibility_changed):
		bag_window.visibility_changed.connect(_on_bag_window_visibility_changed)


func _on_bag_button_pressed() -> void:
	if bag_window:
		bag_window.visible = not bag_window.visible


func _on_bag_window_visibility_changed() -> void:
	_update_bag_button_visual()


func _update_bag_button_visual() -> void:
	if not bag_button:
		return
	var expanded: bool = bag_window != null and is_instance_valid(bag_window) and bag_window.visible
	if expanded:
		bag_button.text = BAG_BTN_TEXT_CLOSE
		bag_button.theme_type_variation = BAG_THEME_EXPANDED
	else:
		bag_button.text = BAG_BTN_TEXT_EXPAND
		bag_button.theme_type_variation = BAG_THEME_COLLAPSED


# ========== 格子收集 ==========

func _collect_slots() -> void:
	_slots.clear()
	if slot_grid:
		for c: Node in slot_grid.get_children():
			if c is TextureButton:
				_slots.append(c as TextureButton)
	var n: int = mini(_slots.size(), slot_count)
	if _slots.size() > n:
		_slots.resize(n)
	for i: int in range(_slots.size()):
		_slots[i].set("slot_index", slot_index_base + i)


# ========== 供 peer 调用：跨区拖拽高亮 ==========

func update_drop_highlight_for_drag(from_slot: int, global_px: Vector2) -> void:
	for s: TextureButton in _slots:
		var si: int = int(s.get("slot_index"))
		var active: bool = s.get_global_rect().has_point(global_px) and si != from_slot
		s.call("set_drop_preview_active", active)


func find_slot_index_under_global_point(px: Vector2) -> int:
	for s: TextureButton in _slots:
		if s.get_global_rect().has_point(px):
			return int(s.get("slot_index"))
	return -1


# ========== 刷新格子 ==========

func _on_inventory_changed() -> void:
	_refresh_all_slots()


func _on_inventory_cooldown_tick() -> void:
	_refresh_all_slots()


func _refresh_all_slots() -> void:
	for s: TextureButton in _slots:
		var idx: int = int(s.get("slot_index"))
		var iid: StringName = InventoryRuntimeScript.get_slot_item_id(idx)
		var ct: int = InventoryRuntimeScript.get_slot_count(idx)
		var cd_rem: float = InventoryRuntimeScript.get_slot_cooldown_remaining(idx)
		var cd_max: float = InventoryRuntimeScript.get_slot_cooldown_max_for_slot(idx)
		var hk: String = ""
		var show_badge: bool = false
		if idx < InventoryRuntimeScript.get_hotbar_size():
			hk = str(idx + 1)
			show_badge = _slot_supports_hotkey_use(iid)
		s.call("apply_slot_state", iid, ct, cd_rem, cd_max, hk, show_badge)
	if _drag_active or _pending_drag_slot >= 0:
		return
	if _hover_slot_for_tooltip >= 0:
		var hid: StringName = InventoryRuntimeScript.get_slot_item_id(_hover_slot_for_tooltip)
		if hid.is_empty():
			_hide_item_tooltip()
		elif item_tooltip and item_tooltip.has_method("show_for_item") and hid != _tooltip_item_id:
			_tooltip_item_id = hid
			var hs: TextureButton = _find_slot_node(_hover_slot_for_tooltip)
			if hs:
				item_tooltip.call("show_for_item", hid, hs.get_global_rect())


func _slot_supports_hotkey_use(item_id: StringName) -> bool:
	if item_id.is_empty():
		return false
	var base: Resource = GameDataScript.get_item_data(item_id) as Resource
	if base == null or base.get_script() != ITEM_DATA_SCRIPT:
		return false
	if int(base.get("item_type")) != ItemData.ItemType.CONSUMABLE:
		return false
	var cons: Resource = GameDataScript.get_consumable_data(item_id) as Resource
	if cons == null or cons.get_script() != CONSUMABLE_DATA_SCRIPT:
		return false
	var ctype: int = int(cons.get("consumable_type"))
	return (
		ctype == ConsumableData.ConsumableType.POTION
		or ctype == ConsumableData.ConsumableType.MAGAZINE
	)


# ========== 输入：GUI 格子 ==========

func _on_slot_gui_input(event: InputEvent, slot_index: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not InventoryRuntimeScript.get_slot_item_id(slot_index).is_empty():
				_pending_drag_slot = slot_index
				_drag_start_global = mb.global_position
				_hover_slot_for_tooltip = -1
				_hide_item_tooltip()


func _on_slot_mouse_entered(slot_index: int) -> void:
	if _drag_active or _pending_drag_slot >= 0:
		return
	_hover_slot_for_tooltip = slot_index
	var iid: StringName = InventoryRuntimeScript.get_slot_item_id(slot_index)
	if iid.is_empty():
		_hide_item_tooltip()
		return
	_tooltip_item_id = iid
	if item_tooltip and item_tooltip.has_method("show_for_item"):
		var slot: TextureButton = _find_slot_node(slot_index)
		if slot:
			item_tooltip.call("show_for_item", iid, slot.get_global_rect())


func _on_slot_mouse_exited() -> void:
	if _drag_active or _pending_drag_slot >= 0:
		return
	_hover_slot_for_tooltip = -1
	_hide_item_tooltip()


func _hide_item_tooltip() -> void:
	_tooltip_item_id = &""
	if item_tooltip and item_tooltip.has_method("hide_tooltip"):
		item_tooltip.call("hide_tooltip")


func _find_slot_node(slot_index: int) -> TextureButton:
	for s: TextureButton in _slots:
		if int(s.get("slot_index")) == slot_index:
			return s
	return null


# ========== 拖拽 ==========

func _begin_drag(from_slot: int) -> void:
	_drag_active = true
	_drag_from_slot = from_slot
	_pending_drag_slot = -1
	set_process(true)
	var iid: StringName = InventoryRuntimeScript.get_slot_item_id(from_slot)
	if drag_ghost:
		var tex: Texture2D = null
		var base: ItemData = GameDataScript.get_item_data(iid)
		if base:
			if base.icon:
				tex = base.icon
			elif base.icon_path != "":
				tex = load(base.icon_path) as Texture2D
		drag_ghost.texture = tex
		drag_ghost.visible = tex != null
		drag_ghost.modulate = Color(1, 1, 1, 0.78)
		drag_ghost.custom_minimum_size = Vector2(48, 48)
		drag_ghost.size = Vector2(48, 48)
	_hide_item_tooltip()
	_update_drop_highlights()


func _finish_drag(global_mouse: Vector2) -> void:
	if not _drag_active:
		return
	_clear_drop_highlights()
	var target: int = find_slot_index_under_global_point(global_mouse)
	if target < 0 and peer and peer.visible:
		target = peer.find_slot_index_under_global_point(global_mouse)
	if target >= 0 and target != _drag_from_slot:
		InventoryEventBus.emit_player_item_move_requested(_drag_from_slot, target)
	elif not is_global_point_in_inventory_bounds(global_mouse):
		InventoryEventBus.emit_player_item_discard_requested(_drag_from_slot, _viewport_to_world(global_mouse))
	if drag_ghost:
		drag_ghost.visible = false
	_drag_active = false
	_drag_from_slot = -1
	set_process(false)


func _update_drop_highlights() -> void:
	if not _drag_active:
		return
	var p: Vector2 = get_global_mouse_position()
	update_drop_highlight_for_drag(_drag_from_slot, p)
	if peer and peer.visible:
		peer.update_drop_highlight_for_drag(_drag_from_slot, p)


func clear_drop_highlights_local() -> void:
	for s: TextureButton in _slots:
		s.call("set_drop_preview_active", false)


func _clear_drop_highlights() -> void:
	clear_drop_highlights_local()
	if peer and peer.visible:
		peer.clear_drop_highlights_local()


## 鼠标是否仍在本栏或已展开的 peer（扩展背包）面板矩形内；离开该区域则视为「拖到世界」可丢弃。
func is_global_point_in_inventory_bounds(px: Vector2) -> bool:
	if get_global_rect().has_point(px):
		return true
	if peer and is_instance_valid(peer) and peer.visible and peer.get_global_rect().has_point(px):
		return true
	return false


func _viewport_to_world(px: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * px
