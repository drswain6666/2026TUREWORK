## Buff 图标 (Buff Icon)
## 显示单个 Buff 的图标、剩余时间和堆叠层数
## 参考 SpellButton 的实现模式
class_name BuffIcon
extends TextureButton

## 关联的 Buff 实例
var buff_instance: BuffInstance

## Buff 图标纹理显示节点
@export var icon: TextureRect

## 冷却进度条（用于显示剩余时间遮罩）
@export var progress_bar: TextureProgressBar

## 剩余时间文本标签
@export var time_label: Label

## 堆叠层数文本标签
@export var stack_label: Label

var _display_update_interval: float = 0.1
var _display_update_timer: float = 0.0
var _last_time_text: String = ""
var _last_progress_value: float = -1.0


func _ready() -> void:
	set_process(false)


## 初始化图标
func setup(instance: BuffInstance) -> void:
	buff_instance = instance

	# 设置图标
	if buff_instance.buff_data.icon:
		icon.texture = buff_instance.buff_data.icon
	elif not String(buff_instance.buff_data.icon_path).is_empty():
		var loaded_icon := load(buff_instance.buff_data.icon_path) as Texture2D
		if loaded_icon:
			icon.texture = loaded_icon

	# 设置进度条最大值（用于遮罩效果）
	if not buff_instance.is_permanent:
		progress_bar.max_value = buff_instance.buff_data.duration
		progress_bar.value = buff_instance.remaining_time
		progress_bar.visible = true
	else:
		progress_bar.visible = false

	# 根据 Buff 类型设置颜色调
	if buff_instance.buff_data.buff_type == BuffData.BuffType.DEBUFF:
		modulate = Color(1.0, 0.7, 0.7)  # 红色调
	else:
		modulate = Color(0.7, 1.0, 0.7)  # 绿色调

	# 更新堆叠显示
	_update_stack_display()

	# 连接堆叠变化信号
	if not buff_instance.stacks_changed.is_connected(_on_stacks_changed):
		buff_instance.stacks_changed.connect(_on_stacks_changed)

	# 启用更新
	_display_update_timer = randf_range(0.0, _display_update_interval)
	set_process(true)


func _process(_delta: float) -> void:
	if not buff_instance or buff_instance.is_expired:
		set_process(false)
		return

	_display_update_timer -= _delta
	if _display_update_timer > 0.0:
		return
	_display_update_timer = _display_update_interval
	_update_time_display()

	# 更新进度条遮罩
	if not buff_instance.is_permanent:
		if not is_equal_approx(_last_progress_value, buff_instance.remaining_time):
			_last_progress_value = buff_instance.remaining_time
			progress_bar.value = buff_instance.remaining_time


## 更新剩余时间显示
func _update_time_display() -> void:
	if buff_instance.is_permanent:
		if _last_time_text != "":
			_last_time_text = ""
			time_label.text = ""
	else:
		# 参考 SpellButton 的写法，使用固定宽度格式化
		var next_text: String = "%3.1f" % buff_instance.remaining_time
		if _last_time_text != next_text:
			_last_time_text = next_text
			time_label.text = next_text


## 更新堆叠层数显示
func _update_stack_display() -> void:
	if buff_instance.current_stacks > 1:
		stack_label.text = "x%d" % buff_instance.current_stacks
		stack_label.visible = true
	else:
		stack_label.visible = false


## 堆叠变化回调
func _on_stacks_changed(_old: int, _new: int) -> void:
	_update_stack_display()
