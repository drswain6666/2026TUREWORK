## 玩家主血/能条（底部右侧）
class_name PlayerVitalsPanel
extends Control

const HealthComponentScript = preload("res://src/framework/components/health_component.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")

@export var health_fill: ColorRect
@export var energy_fill: ColorRect
@export var health_label: Label
@export var energy_label: Label

## 当前绑定的玩家实体及其组件缓存（角色切换时会重绑）
var _character: Entity = null
var _health_component: Node = null
var _energy_component: Node = null
## UI 缓存数值（避免每次都反查组件）
var _current_health: float = 0.0
var _max_health: float = 0.0
var _current_energy: float = 0.0
var _max_energy: float = 0.0
## 首帧/换场景时条形容器宽度常为 0，延迟重算避免血蓝条被算成空条
var _bar_layout_retry_count: int = 0
const _BAR_LAYOUT_MAX_RETRIES: int = 12


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 监听角色就绪事件，支持开局延迟生成角色的场景流程
	if not CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.connect(_on_character_ready)
	if not ProgressionEventBus.attribute_selected.is_connected(_on_attribute_selected_refresh_vitals):
		ProgressionEventBus.attribute_selected.connect(_on_attribute_selected_refresh_vitals)
	# 面板尺寸变化时按新宽度重算填充长度
	resized.connect(_refresh_bars)
	var character := get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)


func _exit_tree() -> void:
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	if ProgressionEventBus.attribute_selected.is_connected(_on_attribute_selected_refresh_vitals):
		ProgressionEventBus.attribute_selected.disconnect(_on_attribute_selected_refresh_vitals)
	# 动态连接的实体信号在退出时统一断开，避免悬空回调
	_disconnect_entity_signals()


## 绑定新角色并同步当前血/能状态。
func _on_character_ready(character: Node) -> void:
	if not (character is Entity):
		return
	if _character == character:
		return

	_disconnect_entity_signals()
	_character = character as Entity
	_health_component = _character.get_component(HealthComponentScript)
	_energy_component = _character.get_component(EnergyComponentScript)

	if _character.has_signal("health_changed") and not _character.health_changed.is_connected(_on_health_changed):
		_character.health_changed.connect(_on_health_changed)
	if _character.has_signal("energy_changed") and not _character.energy_changed.is_connected(_on_energy_changed):
		_character.energy_changed.connect(_on_energy_changed)

	if _health_component:
		_on_health_changed(float(_health_component.current_health), float(_health_component.max_health))
	if _energy_component:
		_on_energy_changed(float(_energy_component.get_current_energy()), float(_energy_component.get_max_energy()))
	_bar_layout_retry_count = 0
	_refresh_bars()
	call_deferred("_refresh_bars")


## 属性三选一等会改 StatContainer；全树暂停时 health_changed 可能漏到本面板，这里在事件总线上补一次拉取。
func _on_attribute_selected_refresh_vitals(entity: Node, _option: Variant) -> void:
	if _character == null or entity != _character:
		return
	call_deferred("_sync_display_from_components")


func _sync_display_from_components() -> void:
	if _character == null or not is_instance_valid(_character):
		return
	_health_component = _character.get_component(HealthComponentScript)
	_energy_component = _character.get_component(EnergyComponentScript)
	if _health_component:
		var cur_h: float = float(_health_component.current_health)
		var max_h: float = float(_health_component.max_health)
		if _character.has_method("get_stat"):
			max_h = maxf(1.0, float(_character.get_stat(StatType.Type.MAX_HEALTH)))
		_on_health_changed(cur_h, max_h)
	if _energy_component:
		var cur_e: float = float(_energy_component.get_current_energy())
		var max_e: float = float(_energy_component.get_max_energy())
		if _character.has_method("get_stat"):
			max_e = maxf(0.0, float(_character.get_stat(StatType.Type.MAX_ENERGY)))
		_on_energy_changed(cur_e, max_e)
	_bar_layout_retry_count = 0
	_refresh_bars()
	call_deferred("_refresh_bars")


## 角色血量变化回调。
func _on_health_changed(current_health: float, max_health: float) -> void:
	_current_health = maxf(0.0, current_health)
	_max_health = maxf(1.0, max_health)
	_refresh_bars()


## 角色能量变化回调。
func _on_energy_changed(current_energy: float, max_energy: float) -> void:
	_current_energy = maxf(0.0, current_energy)
	_max_energy = maxf(0.0, max_energy)
	_refresh_bars()


## 将缓存数值映射为条形长度和文本。
func _refresh_bars() -> void:
	var need_defer: bool = false
	if health_fill and health_fill.get_parent():
		var health_width: float = float(health_fill.get_parent().size.x)
		if health_width <= 1.0:
			need_defer = true
		else:
			var health_reference: float = maxf(1.0, _max_health)
			var health_ratio: float = clampf(_current_health / health_reference, 0.0, 1.0)
			health_fill.offset_right = clampf(health_width * health_ratio, 0.0, health_width)
	if health_label:
		health_label.text = "%d / %d" % [int(round(_current_health)), int(round(_max_health))]

	if energy_fill and energy_fill.get_parent():
		var energy_width: float = float(energy_fill.get_parent().size.x)
		if energy_width <= 1.0:
			need_defer = true
		else:
			var energy_reference: float = maxf(1.0, _max_energy)
			var energy_ratio: float = clampf(_current_energy / energy_reference, 0.0, 1.0)
			energy_fill.offset_right = clampf(energy_width * energy_ratio, 0.0, energy_width)
	if energy_label:
		energy_label.text = "%d / %d" % [int(round(_current_energy)), int(round(_max_energy))]

	if need_defer and _bar_layout_retry_count < _BAR_LAYOUT_MAX_RETRIES:
		_bar_layout_retry_count += 1
		call_deferred("_refresh_bars")
	elif not need_defer:
		_bar_layout_retry_count = 0


## 断开当前角色相关信号并清空缓存引用。
func _disconnect_entity_signals() -> void:
	if _character:
		if _character.has_signal("health_changed") and _character.health_changed.is_connected(_on_health_changed):
			_character.health_changed.disconnect(_on_health_changed)
		if _character.has_signal("energy_changed") and _character.energy_changed.is_connected(_on_energy_changed):
			_character.energy_changed.disconnect(_on_energy_changed)
	_character = null
	_health_component = null
	_energy_component = null
