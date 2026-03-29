## 底部主 HUD 内的背包外壳场景；具体交互与数据绑定在子节点 [InventoryUI]。
class_name InventoryPanel
extends PanelContainer

## 外部注入的物品悬停提示框（由 BattleHUD 在 _ready 里赋值）
@export var item_tooltip: ItemTooltipPanel

@onready var inventory: InventoryUI = $MarginContainer/RootVBox as InventoryUI


func _ready() -> void:
	if inventory and item_tooltip:
		inventory.item_tooltip = item_tooltip
