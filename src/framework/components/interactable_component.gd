## 交互组件 (Interactable Component)
## 负责捕捉鼠标交互（悬停、点击），并在逻辑与表现层之间同步交互反馈。
class_name InteractableComponent
extends Area2D

signal hovered_started
signal hovered_ended

@export_group("设置")
## 此单位被悬停时，鼠标应显示的样式
@export var cursor_type: int = 1 # 对应 CursorManager.CursorType.ATTACK

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)

func _ready() -> void:
	# 确保 Area2D 配置正确
	input_pickable = true
	monitoring = false # 交互组件不需要监控其他 Area
	monitorable = true # 但需要被射线检测看到（可选）
	
	# 设置统一的物理交互层：第 6 格
	collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_INTERACTABLE)
	collision_mask = 0 # 交互层本身不看别人
	
	# 设置很高或很低的 z_index 看看有没有变化？不，先打印。
	# print("--- [%s] InteractableComponent Ready! Pickable: %s ---" % [get_parent().name, input_pickable])
	
	# 连接自身信号
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	
	# 连接父实体的死亡信号，确保死亡时清理状态（避免 lambda 捕获在对象释放后失效）
	if entity:
		if not entity.died.is_connected(_on_owner_entity_died):
			entity.died.connect(_on_owner_entity_died)

func _on_mouse_entered() -> void:
	# print(">>> [INTERACTION] MOUSE ENTERED: ", entity.name if entity else name)
	hovered_started.emit()
	
	if is_instance_valid(CursorManager):
		CursorManager.set_hover_cursor(cursor_type)
	
	# 可以在这里触发父级 Visual 的高亮逻辑
	_toggle_highlight(true)

func _on_mouse_exited() -> void:
	# print("<<< [INTERACTION] MOUSE EXITED: ", get_parent().name)
	hovered_ended.emit()
	
	if is_instance_valid(CursorManager):
		CursorManager.clear_hover_cursor()
		
	_toggle_highlight(false)


func _on_owner_entity_died(_dead_entity: Node) -> void:
	if not is_instance_valid(self):
		return
	_on_mouse_exited()

func _toggle_highlight(active: bool) -> void:
	if entity:
		if entity.has_method("set_highlight"):
			entity.set_highlight(active)
		else:
			var visual = entity.get_visual()
			if visual and visual.has_method("set_highlight"):
				visual.set_highlight(active)
