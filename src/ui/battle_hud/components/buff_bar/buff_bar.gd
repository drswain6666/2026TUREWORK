## Buff 栏 (Buff Bar)
## 显示角色当前所有活跃的 Buff 图标
## 动态添加和移除 Buff 图标
class_name BuffBar
extends HBoxContainer

## BuffIcon 场景预制体
@export var buff_icon_scene: PackedScene

## 是否在运行时清除预设图标
@export var clear_preview_on_play: bool = true

## 角色引用
var _character: Node
var _buff_comp: BuffComponent = null

## Buff ID 到图标的映射
var _buff_icons: Dictionary = {}  # { buff_id: BuffIcon }


func _ready() -> void:
	# 清除预设的预览图标
	if clear_preview_on_play and not Engine.is_editor_hint():
		_clear_preview_icons()

	# 监听角色准备就绪信号
	CombatEventBus.character_ready.connect(_on_character_ready)

	# 如果角色已经存在，手动初始化
	var character = get_tree().get_first_node_in_group("character")
	if character:
		_on_character_ready(character)


## 清除预设的预览图标
func _clear_preview_icons() -> void:
	for child in get_children():
		if child is BuffIcon:
			child.queue_free()


func _exit_tree() -> void:
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	_disconnect_buff_signals()


func _on_character_ready(character: Node) -> void:
	if _character == character:
		return

	_disconnect_buff_signals()
	clear_all()
	_character = character

	# 获取角色的 BuffComponent
	if not _character.has_method("get_component"):
		# 某些角色可能没有组件系统，这是正常的（如简单的敌人）
		return

	var buff_comp: BuffComponent = _character.get_component(BuffComponent)
	_buff_comp = buff_comp
	if not _buff_comp:
		# 某些角色可能不需要 BuffComponent，这是正常的
		# 只在调试模式下显示警告，避免日志污染
		if OS.is_debug_build():
			push_warning("[BuffBar] 角色 '%s' 没有 BuffComponent（这是正常的，如果该角色不需要 Buff 系统）" % _character.name)
		return

	# 连接信号
	if not _buff_comp.buff_applied.is_connected(_on_buff_applied):
		_buff_comp.buff_applied.connect(_on_buff_applied)
	if not _buff_comp.buff_removed.is_connected(_on_buff_removed):
		_buff_comp.buff_removed.connect(_on_buff_removed)
	if not _buff_comp.buff_stacks_changed.is_connected(_on_buff_stacks_changed):
		_buff_comp.buff_stacks_changed.connect(_on_buff_stacks_changed)

	# 同步已存在的 Buff（处理场景加载顺序问题）
	for buff_instance in _buff_comp.get_all_buffs():
		_on_buff_applied(buff_instance.get_buff_id(), buff_instance)


func _disconnect_buff_signals() -> void:
	if _buff_comp:
		if _buff_comp.buff_applied.is_connected(_on_buff_applied):
			_buff_comp.buff_applied.disconnect(_on_buff_applied)
		if _buff_comp.buff_removed.is_connected(_on_buff_removed):
			_buff_comp.buff_removed.disconnect(_on_buff_removed)
		if _buff_comp.buff_stacks_changed.is_connected(_on_buff_stacks_changed):
			_buff_comp.buff_stacks_changed.disconnect(_on_buff_stacks_changed)
	_buff_comp = null


## Buff 应用时创建图标
func _on_buff_applied(buff_id: StringName, instance: BuffInstance) -> void:
	# 隐藏类型的 Buff 不显示
	if instance.buff_data.buff_type == BuffData.BuffType.HIDDEN:
		return

	# 如果已存在则跳过
	if _buff_icons.has(buff_id):
		return

	# 创建图标
	var icon: BuffIcon
	if buff_icon_scene:
		icon = buff_icon_scene.instantiate() as BuffIcon
	else:
		# 如果没有配置场景，尝试加载默认场景
		var default_scene = load("res://src/ui/battle_hud/components/buff_bar/buff_icon.tscn")
		if default_scene:
			icon = default_scene.instantiate() as BuffIcon
		else:
			push_warning("[BuffBar] 无法创建 BuffIcon")
			return

	if not icon:
		return

	add_child(icon)
	icon.setup(instance)
	_buff_icons[buff_id] = icon


## Buff 移除时销毁图标
func _on_buff_removed(buff_id: StringName) -> void:
	if _buff_icons.has(buff_id):
		var icon = _buff_icons[buff_id]
		if is_instance_valid(icon):
			icon.queue_free()
		_buff_icons.erase(buff_id)


## Buff 堆叠变化时更新图标
func _on_buff_stacks_changed(_buff_id: StringName, _stacks: int) -> void:
	# 堆叠更新由 BuffIcon 自己处理（通过信号）
	pass


## 清空所有图标
func clear_all() -> void:
	for icon in _buff_icons.values():
		if is_instance_valid(icon):
			icon.queue_free()
	_buff_icons.clear()
