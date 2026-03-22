## 血条组件 (Health Bar)
##
## 可复用的血条 UI，支持延迟扣血动画。
## [br]会自动适应父容器尺寸变化。
class_name HealthBar
extends Control

## 血量变化信号
signal health_changed(current: float, max_hp: float)

# ========== 节点引用（在场景中配置） ==========

## 当前血量条
@export var health_fill: ColorRect
## 延迟血量条
@export var delayed_fill: ColorRect
## 护盾条（可选）
@export var shield_fill: ColorRect
## 能量条（可选）
@export var energy_fill: ColorRect
## 血量文字
@export var health_label: Label

# ========== 动画配置 ==========

@export_group("动画")
## 延迟开始时间
@export var delay_time: float = 0.4
## 延迟条速度（每秒百分比）
@export var delay_speed: float = 0.5
## 护盾条颜色（可在 Inspector 配置）
@export var shield_color: Color = Color(0.25, 0.62, 1.0, 0.9)
## 能量条颜色（可在 Inspector 配置）
@export var energy_color: Color = Color(0.65, 0.35, 0.95, 0.95)

# ========== 内部变量 ==========

var _max_health: float = 100.0
var _current_health: float = 100.0
var _delayed_health: float = 100.0
var _current_shield: float = 0.0
var _shield_reference_max: float = 0.0
var _current_energy: float = 0.0
var _energy_reference_max: float = 0.0
var _delay_timer: float = 0.0
var _waiting_delay: bool = false
var _last_health_label_text: String = ""
var _last_shield_width: float = -1.0
var _last_energy_width: float = -1.0


func _ready() -> void:
	# 仅在延迟扣血动画运行时启用 _process，避免空转。
	set_process(false)
	# 监听尺寸变化
	resized.connect(_on_resized)
	_update_display()


func _on_resized() -> void:
	_update_display()


func _process(delta: float) -> void:
	if _delayed_health > _current_health:
		if _waiting_delay:
			_delay_timer -= delta
			if _delay_timer <= 0:
				_waiting_delay = false
		else:
			var decrease: float = _max_health * delay_speed * delta
			_delayed_health = max(_current_health, _delayed_health - decrease)
			_update_delayed_bar()
		return

	# 动画结束后立即停更，下一次扣血时再启用。
	set_process(false)


## 获取血条容器的宽度
func _get_bar_width() -> float:
	if health_fill and health_fill.get_parent():
		return health_fill.get_parent().size.x
	return 100.0


## 获取护盾条容器宽度（与血条分离时使用）
func _get_shield_bar_width() -> float:
	if shield_fill and shield_fill.get_parent():
		return shield_fill.get_parent().size.x
	return _get_bar_width()


## 获取能量条容器宽度（与血条分离时使用）
func _get_energy_bar_width() -> float:
	if energy_fill and energy_fill.get_parent():
		return energy_fill.get_parent().size.x
	return _get_bar_width()


## 设置血量值
func set_health(current: float, max_hp: float = -1.0) -> void:
	if max_hp > 0:
		_max_health = maxf(1.0, max_hp)
		_delayed_health = minf(_delayed_health, _max_health)

	var old_health: float = _current_health
	_current_health = clamp(current, 0.0, _max_health)

	# 扣血触发延迟动画
	if _current_health < old_health:
		_waiting_delay = true
		_delay_timer = delay_time
		_delayed_health = max(_delayed_health, old_health)
		set_process(true)
	elif _current_health > old_health:
		_delayed_health = _current_health

	_update_display()
	health_changed.emit(_current_health, _max_health)


## 设置最大血量
func set_max_health(value: float) -> void:
	_max_health = max(1.0, value)
	_current_health = min(_current_health, _max_health)
	_delayed_health = min(_delayed_health, _max_health)
	_update_display()


## 立即同步（无动画）
func snap() -> void:
	_delayed_health = _current_health
	_waiting_delay = false
	set_process(false)
	_update_display()


func _update_display() -> void:
	_update_health_bar()
	_update_delayed_bar()
	_update_shield_bar()
	_update_energy_bar()
	_update_label()


func _update_health_bar() -> void:
	if not health_fill:
		return
	var bar_width: float = _get_bar_width()
	var ratio: float = _current_health / _max_health if _max_health > 0 else 0.0
	ratio = clampf(ratio, 0.0, 1.0)
	# 使用 offset 而不是直接写 size，避免锚点布局覆盖导致警告
	health_fill.offset_right = bar_width * ratio


func _update_delayed_bar() -> void:
	if not delayed_fill:
		return
	var bar_width: float = _get_bar_width()
	var ratio: float = _delayed_health / _max_health if _max_health > 0 else 0.0
	ratio = clampf(ratio, 0.0, 1.0)
	# 同上，保持与锚点布局兼容
	delayed_fill.offset_right = bar_width * ratio


func _update_shield_bar() -> void:
	if not shield_fill:
		return
	shield_fill.color = shield_color
	var bar_width: float = _get_shield_bar_width()
	var reference_max := maxf(1.0, _shield_reference_max)
	var ratio: float = clampf(_current_shield / reference_max, 0.0, 1.0)
	shield_fill.visible = _current_shield > 0.0
	var next_width: float = bar_width * ratio
	if not is_equal_approx(_last_shield_width, next_width):
		_last_shield_width = next_width
		shield_fill.offset_right = next_width


func _update_energy_bar() -> void:
	if not energy_fill:
		return
	energy_fill.color = energy_color
	var bar_width: float = _get_energy_bar_width()
	var reference_max := maxf(1.0, _energy_reference_max)
	var ratio: float = clampf(_current_energy / reference_max, 0.0, 1.0)
	energy_fill.visible = _current_energy > 0.0
	var next_width: float = bar_width * ratio
	if not is_equal_approx(_last_energy_width, next_width):
		_last_energy_width = next_width
		energy_fill.offset_right = next_width


func _update_label() -> void:
	if not health_label:
		return
	var next_text: String = "%d / %d" % [int(_current_health), int(_max_health)]
	if _last_health_label_text != next_text:
		_last_health_label_text = next_text
		health_label.text = next_text


## 获取当前血量
func get_health() -> float:
	return _current_health


## 获取最大血量
func get_max_health() -> float:
	return _max_health


## 设置护盾值（参考上限一般传 max_hp）
func set_shield(current_shield: float, reference_max: float = -1.0) -> void:
	if reference_max >= 0.0:
		_shield_reference_max = maxf(0.0, reference_max)
	_current_shield = maxf(0.0, current_shield)
	_update_shield_bar()


## 设置能量值（参考上限一般传 max_energy）
func set_energy(current_energy: float, reference_max: float = -1.0) -> void:
	if reference_max >= 0.0:
		_energy_reference_max = maxf(0.0, reference_max)
	_current_energy = maxf(0.0, current_energy)
	_update_energy_bar()
