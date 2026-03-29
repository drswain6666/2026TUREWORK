## 扩展背包窗口（槽位 6–11），挂在 BattleHUD/Control 下，与 BottomMainHud 同级；打开时对齐到 [InventoryPanel] 上方。
class_name InventoryBagWindow
extends PanelContainer

const GAP_ABOVE_PANEL: float = 8.0

@export var item_tooltip: ItemTooltipPanel
## 底栏 [InventoryPanel]，用于水平居中对齐并把窗口放在其上方（由 BattleHUD 赋值）
@export var align_above_target: Control

@onready var inventory: InventoryUI = $MarginContainer/RootVBox as InventoryUI


func _ready() -> void:
	visible = false
	top_level = true
	visibility_changed.connect(_on_visibility_changed)
	var vp: Viewport = get_viewport()
	if vp and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	call_deferred("_sync_tooltip")


func _sync_tooltip() -> void:
	if inventory and item_tooltip:
		inventory.item_tooltip = item_tooltip


func _on_visibility_changed() -> void:
	if visible:
		realign_above_target()


func _on_viewport_resized() -> void:
	if visible:
		realign_above_target()


## 将窗口底边贴在目标顶边之上，并与目标同宽向心对齐（水平居中）。
func realign_above_target() -> void:
	call_deferred("_do_realign_above_target")


func _do_realign_above_target() -> void:
	if not visible or not is_instance_valid(align_above_target) or not is_inside_tree():
		return
	if not align_above_target.is_visible_in_tree():
		return
	reset_size()
	var panel_r: Rect2 = align_above_target.get_global_rect()
	var sz: Vector2 = get_combined_minimum_size()
	if sz.x < 1.0 or sz.y < 1.0:
		sz = size
	size = sz
	var x: float = panel_r.position.x + (panel_r.size.x - sz.x) * 0.5
	var y: float = panel_r.position.y - sz.y - GAP_ABOVE_PANEL
	global_position = Vector2(x, y)
