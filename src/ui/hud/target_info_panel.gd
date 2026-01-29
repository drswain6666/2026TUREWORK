## 目标信息面板 (Target Info Panel)
##
## 显示选中敌人的信息，点击敌人时显示。
## [br]在场景中配置节点引用，脚本只更新数据。
class_name TargetInfoPanel
extends Control

# ========== 节点引用（在场景中配置） ==========

@export_group("节点引用")
@export var name_label: Label
@export var health_bar: HealthBar
@export var attack_label: Label
@export var defense_label: Label
@export var speed_label: Label

# ========== 内部变量 ==========

var _target: Node = null


func _ready() -> void:
	EventBus.entity_selected.connect(_on_entity_selected)
	EventBus.entity_deselected.connect(_on_entity_deselected)
	visible = false


func _on_entity_selected(entity: Node) -> void:
	if not entity:
		return
	
	_disconnect_target()
	_target = entity
	_connect_target()
	_update_display()
	visible = true
	
	# 更新 EventBus 的当前选中实体（用于技能目标选择）
	EventBus.current_selected_entity = entity


func _on_entity_deselected() -> void:
	_disconnect_target()
	_target = null
	visible = false
	
	# 清除 EventBus 的当前选中实体
	EventBus.current_selected_entity = null


func _connect_target() -> void:
	if not _target or not _target.has_method("get_component"):
		return
	
	var health_comp: HealthComponent = _target.get_component(HealthComponent)
	if health_comp and not health_comp.health_changed.is_connected(_on_health_changed):
		health_comp.health_changed.connect(_on_health_changed)
	
	var stat_container: StatContainer = _target.get_component(StatContainer)
	if stat_container and not stat_container.stat_changed.is_connected(_on_stat_changed):
		stat_container.stat_changed.connect(_on_stat_changed)
	
	if _target.has_signal("died") and not _target.died.is_connected(_on_target_died):
		_target.died.connect(_on_target_died)


func _disconnect_target() -> void:
	if not _target or not _target.has_method("get_component"):
		return
	
	var health_comp: HealthComponent = _target.get_component(HealthComponent)
	if health_comp and health_comp.health_changed.is_connected(_on_health_changed):
		health_comp.health_changed.disconnect(_on_health_changed)
	
	var stat_container: StatContainer = _target.get_component(StatContainer)
	if stat_container and stat_container.stat_changed.is_connected(_on_stat_changed):
		stat_container.stat_changed.disconnect(_on_stat_changed)
	
	if _target.has_signal("died") and _target.died.is_connected(_on_target_died):
		_target.died.disconnect(_on_target_died)


func _on_health_changed(current: float, max_hp: float) -> void:
	if health_bar:
		health_bar.set_health(current, max_hp)


func _on_stat_changed(_type: int, _old: float, _new: float) -> void:
	_update_stats()


func _on_target_died() -> void:
	EventBus.entity_deselected.emit()


func _update_display() -> void:
	if not _target:
		return
	
	# 名称
	if name_label:
		var target_name: String = _target.name
		if _target.get("stats") and _target.stats and _target.stats.get("entity_name"):
			target_name = _target.stats.entity_name
		name_label.text = target_name
	
	# 血量
	if health_bar and _target.has_method("get_component"):
		var health_comp: HealthComponent = _target.get_component(HealthComponent)
		if health_comp:
			health_bar.set_health(health_comp.current_health, health_comp.max_health)
			health_bar.snap()
	
	_update_stats()


func _update_stats() -> void:
	if not _target or not _target.has_method("get_component"):
		return
	
	var stat_container: StatContainer = _target.get_component(StatContainer)
	if not stat_container:
		return
	
	if attack_label:
		attack_label.text = "%.0f" % stat_container.get_stat(StatType.Type.ATTACK_POWER)
	
	if defense_label:
		defense_label.text = "%.0f" % stat_container.get_stat(StatType.Type.DEFENSE)
	
	if speed_label:
		speed_label.text = "%.0f" % stat_container.get_stat(StatType.Type.MOVE_SPEED)
