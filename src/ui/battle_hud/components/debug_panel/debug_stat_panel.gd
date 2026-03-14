## 属性调试面板 (Debug Stat Panel)
##
## 显示角色属性的调试面板。
## [br]在场景中配置节点引用，脚本只更新数据。
class_name DebugStatPanel
extends Control

# ========== 节点引用（在场景中配置） ==========

@export_group("标签引用")
@export var hp_label: Label
@export var speed_label: Label
@export var attack_label: Label
@export var defense_label: Label
@export var crit_rate_label: Label
@export var crit_damage_label: Label

# ========== 内部变量 ==========

var _character: Node = null
var _stat_container: StatContainer = null
var _health_component: HealthComponent = null


## 监听角色就绪事件并尝试绑定当前玩家。
func _ready() -> void:
	if not EventBus.character_ready.is_connected(_on_character_ready):
		EventBus.character_ready.connect(_on_character_ready)

	var character: Node = get_tree().get_first_node_in_group("character")
	if character:
		_on_character_ready(character)


func _exit_tree() -> void:
	if EventBus.character_ready.is_connected(_on_character_ready):
		EventBus.character_ready.disconnect(_on_character_ready)
	_disconnect_current_character_signals()


## 角色切换时重绑组件与信号。
func _on_character_ready(character: Node) -> void:
	if _character == character:
		return

	_disconnect_current_character_signals()
	_character = character
	_stat_container = null
	_health_component = null

	if _character.has_method("get_component"):
		_stat_container = _character.get_component(StatContainer)
		_health_component = _character.get_component(HealthComponent)

	if _stat_container and not _stat_container.stat_changed.is_connected(_on_stat_changed):
		_stat_container.stat_changed.connect(_on_stat_changed)

	if _health_component and not _health_component.health_changed.is_connected(_on_health_changed):
		_health_component.health_changed.connect(_on_health_changed)

	_update_all()


## 断开旧角色的监听，避免重复回调。
func _disconnect_current_character_signals() -> void:
	if _stat_container and _stat_container.stat_changed.is_connected(_on_stat_changed):
		_stat_container.stat_changed.disconnect(_on_stat_changed)
	if _health_component and _health_component.health_changed.is_connected(_on_health_changed):
		_health_component.health_changed.disconnect(_on_health_changed)


## 任意属性变化都触发全量刷新。
func _on_stat_changed(_stat_type: int, _old: float, _new: float) -> void:
	_update_all()


## 生命值变化单独快速刷新 HP 标签。
func _on_health_changed(current: float, max_hp: float) -> void:
	if hp_label:
		hp_label.text = "%d / %d" % [int(current), int(max_hp)]


## 刷新当前面板显示的全部调试属性。
func _update_all() -> void:
	if not _stat_container:
		return

	# 生命值
	if _health_component and hp_label:
		hp_label.text = "%d / %d" % [int(_health_component.current_health), int(_health_component.max_health)]

	# 移动速度
	if speed_label:
		speed_label.text = "%.0f" % _stat_container.get_stat(StatType.Type.MOVE_SPEED)

	# 攻击力
	if attack_label:
		attack_label.text = "%.0f" % _stat_container.get_stat(StatType.Type.ATTACK_POWER)

	# 防御
	if defense_label:
		defense_label.text = "%.0f" % _stat_container.get_stat(StatType.Type.DEFENSE)

	# 暴击率
	if crit_rate_label:
		crit_rate_label.text = "%.0f%%" % (_stat_container.get_stat(StatType.Type.CRIT_RATE) * 100)

	# 暴击伤害
	if crit_damage_label:
		crit_damage_label.text = "%.0f%%" % (_stat_container.get_stat(StatType.Type.CRIT_DAMAGE) * 100)
