## 玩家属性面板（底部左侧）
class_name PlayerStatsPanel
extends PanelContainer

const StatContainerScript = preload("res://src/framework/components/stat_container.gd")

@export var ad_value_label: Label
@export var ap_value_label: Label
@export var armor_value_label: Label
@export var mr_value_label: Label
@export var attack_speed_value_label: Label
@export var haste_value_label: Label
@export var crit_value_label: Label
@export var move_speed_value_label: Label

## 当前角色及其属性容器引用（角色变化时重绑）
var _character: Entity = null
var _stat_container: Node = null


func _ready() -> void:
	# 监听角色就绪，兼容角色晚于 UI 初始化的时序
	if not CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.connect(_on_character_ready)
	var character := get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)


func _exit_tree() -> void:
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	# 防止面板释放后仍接收 stat_changed
	_disconnect_stat_signal()
	_character = null
	_stat_container = null


## 绑定角色，并订阅属性变化事件以刷新面板。
func _on_character_ready(character: Node) -> void:
	if not (character is Entity):
		return
	if _character == character:
		return

	_disconnect_stat_signal()
	_character = character as Entity
	_stat_container = _character.get_component(StatContainerScript)
	if _stat_container and _stat_container.has_signal("stat_changed"):
		if not _stat_container.stat_changed.is_connected(_on_stat_changed):
			_stat_container.stat_changed.connect(_on_stat_changed)
	_refresh_all()


## 任意属性变更后统一全量刷新，保证面板展示一致性。
func _on_stat_changed(_stat_type: int, _old_value: float, _new_value: float) -> void:
	_refresh_all()


## 从角色读取核心战斗属性并刷新所有文本控件。
func _refresh_all() -> void:
	if _character == null:
		return

	var ad: float = _character.get_stat(StatType.Type.ATTACK_POWER)
	var attack_speed: float = _character.get_stat(StatType.Type.ATTACK_SPEED)
	var armor: float = _character.get_stat(StatType.Type.DEFENSE)
	var crit_rate: float = _character.get_stat(StatType.Type.CRIT_RATE)
	var move_speed: float = _character.get_stat(StatType.Type.MOVE_SPEED)

	# 当前项目暂无 AP/MR/急速独立属性，先用稳定占位，后续可平滑接入。
	var ap: float = 0.0
	var mr: float = armor
	var haste: int = 0

	if ad_value_label:
		ad_value_label.text = str(int(round(ad)))
	if ap_value_label:
		ap_value_label.text = str(int(round(ap)))
	if armor_value_label:
		armor_value_label.text = str(int(round(armor)))
	if mr_value_label:
		mr_value_label.text = str(int(round(mr)))
	if attack_speed_value_label:
		attack_speed_value_label.text = "%.2f" % attack_speed
	if haste_value_label:
		haste_value_label.text = str(haste)
	if crit_value_label:
		crit_value_label.text = "%d%%" % int(round(crit_rate * 100.0))
	if move_speed_value_label:
		move_speed_value_label.text = str(int(round(move_speed)))


## 断开旧角色 stat_changed 连接。
func _disconnect_stat_signal() -> void:
	if _stat_container and _stat_container.has_signal("stat_changed"):
		if _stat_container.stat_changed.is_connected(_on_stat_changed):
			_stat_container.stat_changed.disconnect(_on_stat_changed)
